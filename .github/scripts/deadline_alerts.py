#!/usr/bin/env python3
"""Front deadline alerts for matheusvir/zesh.

Reads the "zesh: tasks MVP" board (project 6) and posts, per front:
- Vencidas: assignees (Implementation) or reviewers (Review) whose due date is today or past,
  with the front lead marked when an item is 3 or more days late;
- Fim da sprint: open tasks of a sprint, 3 days before its end and on its last day;
- Segunda-feira only: this week's tasks grouped by owner, and the count of later tasks per sprint.

Sprint end dates come from the sprint labels' descriptions; open pull requests are matched to
issues by the [F1-05]-style tag in their titles. Messages go to DISCORD_FRONT_<n>_WEBHOOK_URL,
falling back to DISCORD_ALERTS_WEBHOOK_URL. Long messages are split under Discord's limit.
DRY_RUN=1 prints the messages without posting them.
"""
import datetime
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.request

OWNER = "matheusvir"
PROJECT_NUMBER = "6"
MAIN_REPO = "zesh"
FORK_REPO = "zepa-machine"
USER_AGENT = "zesh-discord-notifications"
FRONTS = ("front-1", "front-2", "front-3")
ACTIVE_IMPLEMENTATION = ("To Do", "In Progress")
ACTIVE_REVIEW = ("Review",)
ACTIVE_STATUSES = ACTIVE_IMPLEMENTATION + ACTIVE_REVIEW
LEAD_LATE_DAYS = 3
SPRINT_WARNING_DAYS = (3, 0)
MESSAGE_LIMIT = 1800  # Discord rejects content over 2000 characters.
TITLE_LIMIT = 70

SPRINT_LABEL = re.compile(r"^sprint: (\d+)$")
TAG = re.compile(r"\[([A-Z0-9]+-\d+)\]")
DUE_IN_DESCRIPTION = re.compile(r"due (\d{2}/\d{2}/\d{4})")


def today_local():
    try:
        from zoneinfo import ZoneInfo
        zone = ZoneInfo("America/Sao_Paulo")
    except (ImportError, KeyError, OSError, ValueError):
        zone = datetime.timezone(datetime.timedelta(hours=-3))
    return datetime.datetime.now(zone).date()


def parse_date(value):
    if not value:
        return None
    try:
        return datetime.date.fromisoformat(str(value))
    except ValueError:
        return None


def front_of(labels):
    found = [label for label in labels or [] if label in FRONTS]
    return found[0] if len(found) == 1 else None


def sprint_of(labels):
    found = [m.group(1) for label in labels or [] if (m := SPRINT_LABEL.match(label))]
    return f"Sprint {found[0]}" if len(found) == 1 else None


def tag_of(title):
    match = TAG.search(title or "")
    return match.group(1) if match else None


def short(title):
    title = re.sub(r"^\[[A-Z0-9]+-\d+\]\s*", "", title or "")
    return title if len(title) <= TITLE_LIMIT else title[: TITLE_LIMIT - 1] + "…"


def reviewer_of(body):
    """First @login in the Planning table's Reviewer row, or None."""
    match = re.search(r"^\|\s*Reviewer\s*\|[^\n]*?@([A-Za-z0-9-]+)", body or "", re.M | re.I)
    return match.group(1) if match else None


def owners_of(item):
    """Who must act on an item in its current stage: assignees, or the reviewer in Review."""
    if item.get("status") in ACTIVE_REVIEW:
        reviewer = reviewer_of((item.get("content") or {}).get("body"))
        return [reviewer] if reviewer else []
    return list(item.get("assignees") or [])


def due_rows(items, today):
    """One row per active issue with a due date in its current stage."""
    rows = []
    for item in items:
        content = item.get("content") or {}
        if content.get("type") != "Issue":
            continue
        status = item.get("status")
        if status in ACTIVE_IMPLEMENTATION:
            stage, due = "Implementation", parse_date(item.get("impl due"))
        elif status in ACTIVE_REVIEW:
            stage, due = "Review", parse_date(item.get("review due"))
        else:
            continue
        if due is None:
            continue
        rows.append({
            "front": front_of(item.get("labels")),
            "sprint": sprint_of(item.get("labels")),
            "stage": stage,
            "number": content.get("number"),
            "title": item.get("title") or content.get("title") or "",
            "tag": tag_of(item.get("title") or content.get("title")),
            "status": status,
            "due": due,
            "days_late": (today - due).days,
            "people": owners_of(item),
        })
    return rows


def mention(login, user_map):
    user_id = user_map.get(login.casefold())
    return f"<@{user_id}>" if user_id else f"@{login}"


def mention_ids(logins, user_map):
    return {user_map[p.casefold()] for p in logins if p.casefold() in user_map}


def mentions(logins, user_map):
    return ", ".join(mention(login, user_map) for login in logins) or "(sem responsável)"


def pr_suffix(tag, prs):
    refs = prs.get(tag) if tag else None
    return f" · PR {', '.join(refs)}" if refs else ""


def overdue_line(row, prs, lead, user_map):
    days = row["days_late"]
    when = "vence hoje" if days == 0 else f"{days} dia{'s' if days != 1 else ''} de atraso"
    stage = " (revisão)" if row["stage"] == "Review" else ""
    text = (f"• #{row['number']} {short(row['title'])} — {mentions(row['people'], user_map)}{stage}"
            f" · prazo {row['due']:%d/%m}, {when}{pr_suffix(row['tag'], prs)}")
    ids = mention_ids(row["people"], user_map)
    if row["days_late"] >= LEAD_LATE_DAYS:
        if lead:
            text += f" ⚠️ líder {mention(lead, user_map)}"
            ids |= mention_ids([lead], user_map)
        else:
            text += " ⚠️ sem líder configurado"
    return text, ids


def pending_line(item, prs, user_map):
    owners = owners_of(item)
    content = item.get("content") or {}
    text = (f"• #{content.get('number')} {short(item.get('title'))} — {item.get('status')} · "
            f"{mentions(owners, user_map)}{pr_suffix(tag_of(item.get('title')), prs)}")
    return text, mention_ids(owners, user_map)


def sprint_ends_from(labels):
    """Sprint name -> end date, read from the sprint labels' descriptions (e.g. 'Sprint 1, due 15/12/2026')."""
    ends = {}
    for label in labels:
        match = SPRINT_LABEL.match(label.get("name", ""))
        due = DUE_IN_DESCRIPTION.search(label.get("description") or "")
        if match and due:
            ends[f"Sprint {match.group(1)}"] = datetime.datetime.strptime(due.group(1), "%d/%m/%Y").date()
    return ends


def front_blocks(front, front_rows, front_items, today, lead, user_map, prs, monday, sprint_ends):
    """Each block is a list of (text, user_ids) lines; a block is kept only when it has lines."""
    blocks = []
    overdue = sorted((r for r in front_rows if r["days_late"] >= 0), key=lambda r: (-r["days_late"], r["number"]))
    if overdue:
        blocks.append([("**Vencidas ou vencendo hoje**", set())] +
                      [overdue_line(r, prs, lead, user_map) for r in overdue])
    if front is not None:
        for sprint, end in sprint_ends.items():
            for days in SPRINT_WARNING_DAYS:
                if today != end - datetime.timedelta(days=days):
                    continue
                pending = [i for i in front_items if sprint_of(i.get("labels")) == sprint and i.get("status") in ACTIVE_STATUSES]
                if not pending:
                    continue
                if days == 0:
                    heading = f"**⚠️ Último dia da {sprint}: {len(pending)} tarefa(s) ainda aberta(s)**"
                else:
                    heading = f"**⚠️ Fim da {sprint} em {days} dias ({end:%d/%m}): {len(pending)} tarefa(s) ainda aberta(s)**"
                overdue_numbers = {r["number"] for r in overdue}
                listed = [i for i in pending if (i.get("content") or {}).get("number") not in overdue_numbers]
                lines = [(heading, set())] + [pending_line(i, prs, user_map) for i in listed]
                if len(listed) < len(pending):
                    lines.append(("(as demais já estão em Vencidas acima)", set()))
                blocks.append(lines)
    if monday:
        week_start = today - datetime.timedelta(days=today.weekday())
        week_end = week_start + datetime.timedelta(days=6)
        this_week = [r for r in front_rows if r["days_late"] < 0 and r["due"] <= week_end]
        by_person = {}
        for row in sorted(this_week, key=lambda r: (r["due"], r["number"])):
            for person in row["people"] or [None]:
                by_person.setdefault(person, []).append(row)
        if by_person:
            lines = [("**Tarefas desta semana, por responsável**", set())]
            for person in sorted(by_person, key=lambda p: (p is None, (p or "").casefold())):
                who = mention(person, user_map) if person else "(sem responsável)"
                tasks = "; ".join(
                    f"#{r['number']} (prazo {r['due']:%d/%m}{', revisão' if r['stage'] == 'Review' else ''})"
                    for r in by_person[person])
                lines.append((f"• {who} — {tasks}", mention_ids([person], user_map) if person else set()))
            blocks.append(lines)
        later = [r for r in front_rows if r["due"] > week_end]
        if later:
            counts = {}
            for row in later:
                counts[row["sprint"] or "sem sprint"] = counts.get(row["sprint"] or "sem sprint", 0) + 1
            summary = " · ".join(f"{name}: {count}" for name, count in sorted(counts.items()))
            blocks.append([("**Próximas tarefas**", set()), (f"• {summary}", set())])
    return blocks


def pack(front, today, blocks):
    """Greedy split of the blocks into messages under MESSAGE_LIMIT, each with its own header."""
    label = front or "sem frente"
    header = f"📅 Prazos — {label} · {today:%d/%m}"
    messages, current, ids, size, part = [], [header], set(), len(header), 1
    def flush():
        messages.append((front, "\n".join(current), sorted(ids)))
    for block in blocks:
        lines = block + [("", set())]
        for text, line_ids in lines:
            if size + len(text) + 1 > MESSAGE_LIMIT and len(current) > 1:
                flush()
                part += 1
                current = [f"{header} (parte {part})"]
                ids, size = set(), len(current[0])
            current.append(text)
            ids |= line_ids
            size += len(text) + 1
    while current and current[-1] == "":
        current.pop()
    if len(current) > 1 or messages == []:
        flush()
    return messages


def build_messages(items, today, leads, user_map, monday, sprint_ends=None, prs=None):
    """Returns a list of (front, text, user_ids) to post."""
    sprint_ends = sprint_ends or {}
    prs = prs or {}
    rows = due_rows(items, today)
    messages = []
    for front in list(FRONTS) + [None]:
        front_rows = [r for r in rows if r["front"] == front]
        front_items = [i for i in items if front_of(i.get("labels")) == front]
        blocks = front_blocks(front, front_rows, front_items, today, leads.get(front), user_map, prs, monday, sprint_ends)
        if blocks:
            messages.extend(pack(front, today, blocks))
    return messages


def webhook_for(front, env):
    if front:
        url = env.get(f"DISCORD_{front.replace('-', '_').upper()}_WEBHOOK_URL", "").strip()
        if url:
            return url
    return env.get("DISCORD_ALERTS_WEBHOOK_URL", "").strip()


def post(url, text, user_ids):
    data = json.dumps({"content": text, "allowed_mentions": {"parse": [], "users": user_ids}}).encode("utf-8")
    request = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json", "User-Agent": USER_AGENT}, method="POST")
    try:
        with urllib.request.urlopen(request, timeout=8) as response:
            return 200 <= response.status < 300
    except urllib.error.HTTPError as error:
        print(f"Discord returned HTTP {error.code}; message not sent.", file=sys.stderr)
    except Exception:
        # Exception text may contain the webhook URL; never print it.
        print("Discord request failed or timed out; message not sent.", file=sys.stderr)
    return False


def gh_stdout(args, token):
    env = {**os.environ, "GH_TOKEN": token}
    return subprocess.run(["gh", *args], env=env, check=True, capture_output=True, text=True).stdout


def load_board(token):
    try:
        output = gh_stdout(["project", "item-list", PROJECT_NUMBER, "--owner", OWNER, "--limit", "500", "--format", "json"], token)
    except subprocess.CalledProcessError as error:
        # gh's stderr can echo request details; report only the exit code.
        raise SystemExit(f"Could not read the project board (gh exit {error.returncode}); nothing sent.")
    items = json.loads(output).get("items", [])
    if len(items) >= 500:
        print("Warning: the board has 500 or more items; some may be missing.", file=sys.stderr)
    return items


def load_sprint_ends(token):
    try:
        output = gh_stdout(["label", "list", "-R", f"{OWNER}/{MAIN_REPO}", "--limit", "100", "--json", "name,description"], token)
    except (subprocess.CalledProcessError, OSError) as error:
        print(f"Could not read sprint labels (gh exit {error.returncode}); sprint alerts skipped.", file=sys.stderr)
        return {}
    return sprint_ends_from(json.loads(output))


def load_prs(token):
    """Open PRs keyed by issue tag. Fork PRs are shown with their repository, since their numbers differ."""
    prs = {}
    for repo in (MAIN_REPO, FORK_REPO):
        try:
            output = gh_stdout(["pr", "list", "-R", f"{OWNER}/{repo}", "--state", "open", "--limit", "200", "--json", "number,title"], token)
        except (subprocess.CalledProcessError, OSError) as error:
            print(f"Could not read pull requests of {repo} (gh exit {error.returncode}); PR links skipped.", file=sys.stderr)
            continue
        for pr in json.loads(output):
            tag = tag_of(pr.get("title"))
            if tag:
                ref = f"#{pr['number']}" if repo == MAIN_REPO else f"{FORK_REPO} #{pr['number']}"
                prs.setdefault(tag, []).append(ref)
    return prs


def parse_map(name):
    raw = os.environ.get(name, "").strip()
    if not raw:
        return {}
    try:
        value = json.loads(raw)
    except ValueError:
        raise SystemExit(f"{name} is not valid JSON; nothing sent.")
    return {str(key).casefold(): str(val) for key, val in value.items()} if isinstance(value, dict) else {}


def main():
    token = os.environ.get("GH_TOKEN", "").strip()
    if not token:
        raise SystemExit("PROJECT_READ_TOKEN is not set; nothing sent.")
    today = today_local()
    user_map = parse_map("DISCORD_USER_MAP")
    leads = parse_map("DISCORD_FRONT_LEADS")
    items = load_board(token)
    messages = build_messages(items, today, leads, user_map, monday=today.weekday() == 0,
                              sprint_ends=load_sprint_ends(token), prs=load_prs(token))
    if not messages:
        print("Nothing to alert today.")
        return
    dry_run = os.environ.get("DRY_RUN", "") == "1"
    failures = 0
    for front, text, user_ids in messages:
        if dry_run:
            print(f"[dry run] {front or 'sem frente'}:\n{text}\n")
            continue
        url = webhook_for(front, os.environ)
        if not url:
            print(f"No webhook for {front or 'sem frente'}; message not sent.", file=sys.stderr)
            failures += 1
            continue
        if not post(url, text, user_ids):
            failures += 1
    if failures:
        raise SystemExit(1)


if __name__ == "__main__":
    main()

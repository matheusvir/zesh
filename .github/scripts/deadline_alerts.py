#!/usr/bin/env python3
"""Front deadline alerts for matheusvir/zesh.

Reads the "zesh: tasks MVP" board (project 6) and posts, per front:
- assignees, when the Implementation due date is today or past (To Do / In Progress);
- reviewers, when the Review due date is today or past (Review);
- the front lead, when an item is 3 or more days late;
- on Mondays, a summary of the front's active tasks.

Messages go to DISCORD_FRONT_<n>_WEBHOOK_URL. A front without its webhook, and
items without a front label, go to DISCORD_ALERTS_WEBHOOK_URL. A day with nothing
to say posts nothing. DRY_RUN=1 prints the messages without posting them.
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
USER_AGENT = "zesh-discord-notifications"
FRONTS = ("front-1", "front-2", "front-3")
ACTIVE_IMPLEMENTATION = ("To Do", "In Progress")
ACTIVE_REVIEW = ("Review",)
LEAD_LATE_DAYS = 3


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


def reviewer_of(body):
    """First @login in the Planning table's Reviewer row, or None."""
    match = re.search(r"^\|\s*Reviewer\s*\|[^\n]*?@([A-Za-z0-9-]+)", body or "", re.M | re.I)
    return match.group(1) if match else None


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
            people = list(item.get("assignees") or [])
        elif status in ACTIVE_REVIEW:
            stage, due = "Review", parse_date(item.get("review due"))
            reviewer = reviewer_of(content.get("body"))
            people = [reviewer] if reviewer else []
        else:
            continue
        if due is None:
            continue
        rows.append({
            "front": front_of(item.get("labels")),
            "stage": stage,
            "number": content.get("number"),
            "title": item.get("title") or content.get("title") or "",
            "status": status,
            "due": due,
            "days_late": (today - due).days,
            "people": people,
        })
    return rows


def mention(login, user_map):
    user_id = user_map.get(login.casefold())
    return f"<@{user_id}>" if user_id else f"@{login}"


def mentions(logins, user_map):
    return ", ".join(mention(login, user_map) for login in logins) or "(sem responsável)"


def line(row, who, user_map):
    return f"- #{row['number']} {row['title']} — {who} (prazo {row['due'].strftime('%d/%m/%Y')})"


def front_message(front, rows, lead, user_map, monday):
    """Returns (text, user_ids) for one front, or (None, []) when there is nothing to say."""
    sections = []
    implementation = [r for r in rows if r["stage"] == "Implementation" and r["days_late"] >= 0]
    review = [r for r in rows if r["stage"] == "Review" and r["days_late"] >= 0]
    late = [r for r in rows if r["days_late"] >= LEAD_LATE_DAYS]
    if implementation:
        sections.append("**Implementação vencida ou vencendo hoje:**\n" + "\n".join(
            line(r, mentions(r["people"], user_map), user_map) for r in implementation))
    if review:
        sections.append("**Revisão vencida ou vencendo hoje:**\n" + "\n".join(
            line(r, mentions(r["people"], user_map), user_map) for r in review))
    if late:
        who = mention(lead, user_map) if lead else "não configurado"
        sections.append(f"**Atraso de {LEAD_LATE_DAYS} dias ou mais (líder: {who}):**\n" + "\n".join(
            line(r, f"{r['stage'].lower()} com {mentions(r['people'], user_map)}", user_map) for r in late))
    if monday and rows:
        sections.append("**Resumo da semana:**\n" + "\n".join(
            f"- #{r['number']} {r['title']} — {r['status']}, prazo {r['due'].strftime('%d/%m/%Y')}" for r in rows))
    if not sections:
        return None, []
    ids = sorted({uid for uid in (user_map.get(p.casefold()) for r in rows for p in r["people"]) if uid} |
                 ({user_map[lead.casefold()]} if lead and lead.casefold() in user_map else set()))
    label = front or "sem frente"
    return f"📅 **Prazos — {label}**\n" + "\n\n".join(sections), ids


def build_messages(items, today, leads, user_map, monday):
    """Returns a list of (front, text, user_ids) to post."""
    rows = due_rows(items, today)
    messages = []
    for front in list(FRONTS) + [None]:
        front_rows = [r for r in rows if r["front"] == front]
        if front is None and not front_rows:
            continue
        text, ids = front_message(front, front_rows, leads.get(front), user_map, monday)
        if text:
            messages.append((front, text, ids))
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


def load_board(token):
    env = {**os.environ, "GH_TOKEN": token}
    try:
        output = subprocess.run(
            ["gh", "project", "item-list", PROJECT_NUMBER, "--owner", OWNER, "--limit", "500", "--format", "json"],
            env=env, check=True, capture_output=True, text=True,
        ).stdout
    except subprocess.CalledProcessError as error:
        # gh's stderr can echo request details; report only the exit code.
        raise SystemExit(f"Could not read the project board (gh exit {error.returncode}); nothing sent.")
    items = json.loads(output).get("items", [])
    if len(items) >= 500:
        print("Warning: the board has 500 or more items; some may be missing.", file=sys.stderr)
    return items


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
    messages = build_messages(items, today, leads, user_map, monday=today.weekday() == 0)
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

"""Build the README changelog from public GitHub Releases and local summaries."""
from datetime import datetime, timedelta, timezone
from html import escape
import json
from pathlib import Path
import re
import sys

START = "<!-- release-history:start -->"
END = "<!-- release-history:end -->"
BEIJING = timezone(timedelta(hours=8))


def recent_table(releases, changes, repo):
    summaries = dict(re.findall(
        r"^## \[([^\]]+)\][^\n]*\n\n\*\*摘要\*\*[^\S\n]+([^\n]+)", changes, re.M
    ))
    published = [r for r in releases if r.get("published_at") and not r.get("draft")
                 and re.fullmatch(r"v?\d+\.\d+\.\d+(?:[-+][a-zA-Z0-9.+-]+)?", r["tag_name"])]
    if not published:
        raise ValueError("No published versions found. Leaving README unchanged.")
    rows = ["| 发布时间（北京时间） | 版本 | 主要变化 |", "| --- | --- | --- |"]
    for item in sorted(published, key=lambda r: r["published_at"], reverse=True)[:15]:
        tag = item["tag_name"]
        time = datetime.fromisoformat(item["published_at"].replace("Z", "+00:00"))
        time = time.astimezone(BEIJING).strftime("%Y-%m-%d %H:%M")
        text = summaries.get(tag.removeprefix("v"))
        if not text:
            title = (item.get("name") or "").split(" · ", 1)[-1]
            text = " ".join(title.split())[:120] or "查看本版发布说明"
        text = re.sub(r"([\\|\[\]*_\x60])", r"\\\1", escape(text))
        url = f"https://github.com/{repo}/releases/tag/{tag}"
        rows.append(f"| {time} | [{tag}]({url}) | {text} |")
    return "\n".join(rows)


def update(readme, table):
    if readme.count(START) != 1 or readme.count(END) != 1 or readme.index(END) < readme.index(START):
        raise ValueError("Invalid README release-history markers")
    return readme.split(START)[0] + START + "\n" + table + "\n" + END + readme.split(END)[1]


if __name__ == "__main__":
    page = Path("README.md")
    data = (json.loads(line) for line in sys.stdin if line.strip())
    table = recent_table(data, Path("CHANGELOG.md").read_text(), sys.argv[1])
    page.write_text(update(page.read_text(), table))

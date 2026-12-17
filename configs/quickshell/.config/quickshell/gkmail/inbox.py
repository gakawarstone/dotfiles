"""Read Thunderbird's local folder summaries and mbox files without changing them."""
import configparser
import json
import re
import sys
from datetime import datetime
from email import policy
from email.header import decode_header, make_header
from email.parser import BytesParser
from email.utils import parseaddr
from html.parser import HTMLParser
from pathlib import Path


def folders():
    root = Path.home() / ".thunderbird"
    config = configparser.ConfigParser(interpolation=None)
    config.read(root / "profiles.ini")
    profile = root / next(config[s]["Default"] for s in config if s.startswith("Install"))
    prefs = dict(re.findall(r'user_pref\("(mail\.[^"]+)", "([^"]*)"\);',
                            (profile / "prefs.js").read_text()))
    for account in prefs["mail.accountmanager.accounts"].split(","):
        server = prefs[f"mail.account.{account}.server"]
        key = f"mail.server.{server}."
        kind = prefs.get(key + "type")
        if kind in ("imap", "pop3"):
            directory = prefs[key + "directory-rel"].removeprefix("[ProfD]")
            yield server, profile / directory / ("INBOX" if kind == "imap" else "Inbox")


def unescape(value):
    raw = re.sub(rb'\$([a-fA-F0-9]{2})|\\(.)',
                 lambda m: bytes.fromhex(m[1].decode()) if m[1] else m[2], value)
    return raw.decode("utf8", "replace")


def summary(path):
    # Mork stores atom references, rows and incremental changes in the same file.
    data = path.read_bytes().replace(b"\\\n", b"")
    data = re.sub(rb'\\(.)', lambda m: b'$%02X' % m[1][0], data)
    data = re.sub(rb'\(([0-9A-F]+)\s+=', rb'(\1=', data)
    schema, data = data.split(b'(a=c)>',1)[1].split(b'>',1)
    columns = {v: k for k, v in re.findall(rb'\(([0-9A-F]+)=([a-zA-Z-]+)\)', schema)}
    atoms = dict(re.findall(rb'\(([0-9A-F]+)=([^)]*)\)', data))
    rows, members = {}, set()
    # Mask cell values before matching table and row boundaries.
    cells = []
    def mask(match):
        cells.append(match.groups())
        return b'(%d)' % (len(cells)-1)
    data = re.sub(rb'\(\^([0-9A-F]+)([=^])([^)]*)\)', mask, data)
    data = re.sub(rb'\([0-9A-F]+=[^)]*\)', b'', data)
    scope = table = None
    pattern = rb'\{([0-9A-F]+):\^([0-9A-F]+)\s*\{[^}]*\}|(\})|(\[-?)([0-9A-F]+)(?::(\^?\w+))?([^\]]*)\]|(-?[0-9A-F]+)'
    for m in re.finditer(pattern, data):
        if m[1]:
            table, scope = m[1], b'^'+m[2]
        elif m[3]:
            table = scope = None
        elif m[4] and (m[6] or scope) == b'^80':
            uid = m[5]
            if table == b'1':
                members.add(uid)
            if m[4] == b'[-':
                rows[uid] = {}
            row = rows.setdefault(uid, {})
            for index in re.findall(rb'\((\d+)\)', m[7]):
                key, op, value = cells[int(index)]
                row[key] = atoms.get(value,b'') if op == b'^' else value
        elif m[8] and table == b'1' and scope == b'^80':
            if m[8].startswith(b'-'):
                members.discard(m[8][1:])
            else:
                members.add(m[8])
    for uid in sorted(members):
        row = rows.get(uid, {})
        yield uid.decode(), {name.decode():unescape(row[key]) for name,key in columns.items() if key in row}


def decoded(text):
    try:
        return str(make_header(decode_header(text)))
    except (LookupError, UnicodeError, ValueError):
        return text


def headers(uid, row):
    name, address = parseaddr(row.get("sender",""), strict=False)
    sender = decoded(name or address or row.get("sender","")) or "Неизвестный отправитель"
    subject = decoded(row.get("subject","")) or "Без темы"
    stamp = int(row.get("date") or "0",16)
    date = datetime.fromtimestamp(stamp)
    label = date.strftime("%H:%M" if date.date() == datetime.now().date() else "%d.%m.%y")
    return dict(uid=uid, sender=sender, subject=subject, date=label, stamp=stamp,
                initials="".join(word[0] for word in sender.split()[:2]).upper())


class PlainHTML(HTMLParser):
    def __init__(self):
        super().__init__()
        self.parts = []
        self.hidden = 0

    def handle_starttag(self, tag, attrs):
        if tag in ("head", "style", "script", "title"):
            self.hidden += 1
        elif tag in ("br", "p", "div", "tr", "li", "h1", "h2", "h3"):
            self.parts.append("\n")

    def handle_endtag(self, tag):
        if tag in ("head", "style", "script", "title"):
            self.hidden = max(0, self.hidden-1)
        if tag in ("td", "th"):
            self.parts.append(" ")

    def handle_data(self, text):
        if not self.hidden:
            self.parts.append(re.sub(r'\s+', ' ', text))

    def render(self, html):
        self.feed(html)
        self.close()
        lines = (line.strip() for line in ''.join(self.parts).splitlines())
        return '\n'.join(filter(None, lines))


def body(path, row):
    # Read a bounded region, and verify identity in case Thunderbird compacted it.
    size = int(row.get("offlineMsgSize") or row["size"], 16)
    if size > 32*1024*1024:
        raise ValueError("large message")
    with path.open("rb") as f:
        f.seek(int(row["storeToken"]))
        if not f.readline(4096).startswith(b'From '):
            raise ValueError("offset")
        raw = f.read(size+4096).split(b'\nFrom ',1)[0]
    message = BytesParser(policy=policy.default).parsebytes(raw)
    if not row.get("message-id") or str(message["Message-ID"]).strip("<> ") != row["message-id"].strip("<> "):
        raise ValueError("stale index")
    part = message.get_body(preferencelist=("plain","html"))
    text = ""
    if part:
        try:
            text = part.get_content()
        except LookupError:
            text = part.get_payload(decode=True).decode("utf8","replace")
        if part.get_content_type() == "text/html":
            text = PlainHTML().render(text)
    names = [a.get_filename() or "Вложение" for a in message.iter_attachments()]
    text = re.sub(r'\n{4,}', '\n\n', text.replace('\r','').strip())
    if len(text)>150000:
        text = text[:150000]+"\n… Продолжение в Thunderbird"
    return dict(text=text or "Нет текста для просмотра", files="  ·  ".join(names))


def read(target=None):
    items = []
    errors = 0
    for server, path in folders():
        if target and not target.startswith(server+"-"):
            continue
        try:
            for uid, row in summary(path.with_suffix(".msf")):
                if int(row.get("flags") or "0",16) & 0x200008:
                    continue
                key = server+"-"+uid
                if target == key:
                    return body(path, row)
                if not target:
                    items.append(headers(key,row))
        except Exception:
            errors += 1
    if target:
        raise ValueError("unavailable")
    return dict(items=sorted(items,key=lambda m:m["stamp"],reverse=True), errors=errors)


if __name__ == "__main__":
    try:
        result = read(sys.argv[1] if len(sys.argv)>1 else None)
    except Exception:
        result = dict(error=True)
    print(json.dumps(result))

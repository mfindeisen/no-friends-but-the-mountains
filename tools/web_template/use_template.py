#!/usr/bin/env python3
"""Points the "Web" export preset at a custom release template (CI only: the
committed export_presets.cfg keeps the official template).
    python3 tools/web_template/use_template.py <web_release.zip> [export_presets.cfg]"""
import re
import sys

template = sys.argv[1]
path = sys.argv[2] if len(sys.argv) > 2 else "export_presets.cfg"
text = open(path, encoding="utf-8").read()

# Find the preset named "Web", then its [preset.N.options] section.
m = re.search(r'^\[preset\.(\d+)\]\n(?:(?!^\[).*\n)*?^name="Web"$', text, re.M)
if not m:
    sys.exit('no preset named "Web" in ' + path)
head = "[preset.%s.options]" % m.group(1)
start = text.index(head)
end = text.find("\n[", start + len(head))
end = len(text) if end < 0 else end
section = text[start:end]
section, n = re.subn(r'^custom_template/release=".*"$',
                     'custom_template/release="%s"' % template, section, flags=re.M)
if n != 1:
    sys.exit("custom_template/release not found in " + head)
open(path, "w", encoding="utf-8").write(text[:start] + section + text[end:])
print("Web preset uses", template)

import pathlib,re,subprocess,sys
files=subprocess.check_output(['git','ls-files','-z']).decode().split('\0')
pattern=rb'BEGIN [A-Z ]*PRIVATE KEY|sb_secret_[\w-]+|eyJ[\w-]+\.[\w-]+\.[\w-]+|(?:gh[pousr]_|github_pat_|AIza|ASIA|AKIA|xox[baprs]-)[\w-]{12,}|postgres(?:ql)?://[^\s/]+:[^\s/]+@'
for path in filter(None,files):
    if re.search(r'(?i)(?:^|/)\.env|\.(?:p12|p8|key|pem|mobileprovision|bearing|zip|sql|log|pdf)$|(?i:cloud|secrets|bearing-.*)\.json$',path) or re.search(pattern,pathlib.Path(path).read_bytes()):
        sys.exit('Review file before publication: '+path)
html=pathlib.Path('index.html').read_text()
assert 'sb_publishable_' in html and 'default-src \'none\'' in html
assert pathlib.Path('CNAME').read_text().strip()=='bearing.simiele.net'
print('Repository safeguards passed')

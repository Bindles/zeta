from pathlib import Path
import re

new = Path('.freebuff-map-new.md').read_text(encoding='utf-8')
old = Path('.freebuff-map-current.md').read_text(encoding='utf-8')
print('heading count:', new.count('## Earlier work, 2023 to 2025'))
print('all repositories link count:', new.count('[All repositories, newest first]'))
sec = new[new.index('## Earlier work, 2023 to 2025'):new.index('[All repositories, newest first]')]
rows = [l for l in sec.splitlines() if l.startswith('| [')]
print('project rows:', len(rows))
for l in rows:
    if l.count('|') != 4:
        print('BAD PIPES:', l)
names = re.findall(r'\| \[([^\]]+)\]\(https://github\.com/Bindles/([^)]+)\)', sec)
print('link names match slugs:', all(a == b for a, b in names))
kept = ['tweetage_nes', 'superblog', 'fancy-blog', 'stockmaster', 'cool-products-vue', 'stockmaster-fv-final-ajax', 'instag-phoenix', 'product-manager-vapes', 'pfetch-ql-final-turbo', 'rails-hartl-ch3', 'pokedex-svelte', 'rails-htmx-2-phase2', 'happycomponents-elastic-path', 'shirtmanr-3-shop', 'nick-twitter-x', 'vape-site-x', 'adubb-blog-revive', 'shopify-scraper-go', 'portfolio_soft', 'urban-royalty-html', 'pro-wraps', 'burger-shop', 'devx-redo-v2', 'rails8-post-comments-plus', 'speedcode-freestyle', 'speedcode-freestyle-part2']
linked = [b for a, b in names]
missing = [k for k in kept if k not in linked]
extra = [l for l in linked if l not in kept]
print('missing kept projects:', missing)
print('extra/non-kept rows:', extra)
print('old prefix/suffix intact:', old[:old.index('## Earlier work, 2023 to 2025')] == new[:new.index('## Earlier work, 2023 to 2025')], old[old.index('[All repositories, newest first]'):] == new[new.index('[All repositories, newest first]'):])

from pathlib import Path

src = Path('.freebuff-map-current.md')
out = Path('.freebuff-map-new.md')
text = src.read_text(encoding='utf-8')
start = text.index('## Earlier work, 2023 to 2025')
end = text.index('[All repositories, newest first]', start)
section = '''## Earlier work, 2023 to 2025

These are the 2023 and 2024 projects I kept public when I archived duplicates
and unfinished versions. Live pages are linked where they still run.

| Project | What it is | Stack |
|---|---|---|
| [fancy-blog](https://github.com/Bindles/fancy-blog) | Rails 7 blog with PostgreSQL. | Ruby on Rails, PostgreSQL |
| [superblog](https://github.com/Bindles/superblog) | Early Rails blog layout with Bootstrap and article pages. | Ruby on Rails, Bootstrap |
| [adubb-blog-revive](https://github.com/Bindles/adubb-blog-revive) | Blog with Devise users and posts, revived from earlier Adubb blog versions. | Ruby on Rails, Devise |
| [stockmaster](https://github.com/Bindles/stockmaster) | Early stock manager build. | Ruby on Rails |
| [stockmaster-fv-final-ajax](https://github.com/Bindles/stockmaster-fv-final-ajax) | Stock portfolio with a ticker lookup and AJAX search results. | Ruby on Rails, AJAX |
| [product-manager-vapes](https://github.com/Bindles/product-manager-vapes) | Vape product manager with categories and CRUD pages. | Ruby on Rails |
| [pfetch-ql-final-turbo](https://github.com/Bindles/pfetch-ql-final-turbo) | Product manager that fetches live product prices. | Ruby on Rails, Turbo |
| [shirtmanr-3-shop](https://github.com/Bindles/shirtmanr-3-shop) | T-shirt shop with products, logo and colour pickers, and a cart. | Ruby on Rails |
| [vape-site-x](https://github.com/Bindles/vape-site-x) | Vape product catalogue with product lookup and post pages. | Ruby on Rails, Stimulus |
| [urban-royalty-html](https://github.com/Bindles/urban-royalty-html) | T-shirt shop landing page with a product grid and sizes ([live page](https://urban-royalty-html.vercel.app)). | HTML, Tailwind CSS |
| [pro-wraps](https://github.com/Bindles/pro-wraps) | Car-wrap service landing page with services and advantages ([live page](https://pro-wraps.vercel.app)). | HTML, Tailwind CSS |
| [burger-shop](https://github.com/Bindles/burger-shop) | Burger Bliss restaurant page with menu and deals ([live page](https://burger-shop-rho.vercel.app)). | HTML, Tailwind CSS, JavaScript |
| [portfolio_soft](https://github.com/Bindles/portfolio_soft) | Soft portfolio page with skills, LeetCode, GitHub and project sections. | HTML, Tailwind CSS |
| [instag-phoenix](https://github.com/Bindles/instag-phoenix) | Instagram clone. | Elixir, Phoenix |
| [pokedex-svelte](https://github.com/Bindles/pokedex-svelte) | Svelte Pokédex with generation pages and a data export. | Svelte, TypeScript |
| [cool-products-vue](https://github.com/Bindles/cool-products-vue) | Vue product display with a review form and review list. | Vue, JavaScript |
| [shopify-scraper-go](https://github.com/Bindles/shopify-scraper-go) | Command-line tool that downloads all products from a Shopify store as CSV. | Go |
| [rails-htmx-2-phase2](https://github.com/Bindles/rails-htmx-2-phase2) | Rails and HTMX practice pages: posts and comments, sortable colours, and Pokémon lookups. | Ruby on Rails, HTMX |
| [happycomponents-elastic-path](https://github.com/Bindles/happycomponents-elastic-path) | Component browser with search, notifications and sorting controls. | Ruby on Rails, Stimulus |
| [nick-twitter-x](https://github.com/Bindles/nick-twitter-x) | iConnect social feed with Devise users, profiles, posts, comments and friends. | Ruby on Rails, Devise |
| [devx-redo-v2](https://github.com/Bindles/devx-redo-v2) | DevX social app with feed, friendships, conversations, messages and comments. | Ruby on Rails 8, Devise, Turbo |
| [tweetage_nes](https://github.com/Bindles/tweetage_nes) | Tweet app with users, profiles, tweets and comments. | Ruby on Rails 7 |
| [rails8-post-comments-plus](https://github.com/Bindles/rails8-post-comments-plus) | Rails 8 app with items, posts and nested comments. | Ruby on Rails 8 |
| [speedcode-freestyle](https://github.com/Bindles/speedcode-freestyle) | Rails 8 app with Devise users, profiles, posts and messages. | Ruby on Rails 8, Devise |
| [speedcode-freestyle-part2](https://github.com/Bindles/speedcode-freestyle-part2) | Rails 8 practice app with notes, products, items, tweets and messages. | Ruby on Rails 8, Devise |
| [rails-hartl-ch3](https://github.com/Bindles/rails-hartl-ch3) | Rails demo from the Hartl course. | Ruby on Rails |

'''
out.write_text(text[:start] + section + text[end:], encoding='utf-8')
print('old bytes:', len(text.encode('utf-8')), 'new bytes:', len(out.read_text(encoding='utf-8').encode('utf-8')))

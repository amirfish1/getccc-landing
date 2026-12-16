# getccc.dev

https://getccc.dev serves the CCC outreach mirror under its own name. It is a copy of
the `docs/` site from [claude-command-center](https://github.com/amirfish1/claude-command-center),
with user-facing `ccc.amirfish.ai` links rewritten to `getccc.dev`. The mirror is
`noindex,follow`; canonical links still point at `https://ccc.amirfish.ai` so the
outreach domain does not split search ranking.

https://ccc.amirfish.ai stays where it is. Shipped Mac apps check
`https://ccc.amirfish.ai/appcast.xml` for updates, and GitHub Pages can attach
only one custom domain to a repository.

`.github/workflows/sync-site.yml` refreshes this copy every day. Run it sooner
with `gh workflow run sync-site.yml --repo amirfish1/getccc-landing`.

Email links that arrive with only `utm_content` still get
`utm_source=email`, `utm_medium=outreach`, and `utm_campaign=gh-leadgen`,
without leaving getccc.dev. A visit with no campaign tags is left unchanged.

DNS stays at Spaceship. Do not change the MX records: `amir@getccc.dev` is Zoho.
The apex A records point at GitHub Pages (`185.199.108.153`, `185.199.109.153`,
`185.199.110.153`, `185.199.111.153`) and `www` is a CNAME to `amirfish1.github.io`.

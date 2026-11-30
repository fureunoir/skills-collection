# claude-skills-collection

Skills and plugins I use in Claude (Desktop, mobile, Code tab). claude.ai is the only way to deliver them there, by zip upload, so this repo is the source of truth and the build step.

- `sources.txt`: where each one comes from (upstream GitHub repo and path, or `-` for my own).
- `skills/<name>/`: the upstream content as is. Don't edit third-party ones here, `sync.sh` overwrites them.
- `dist/`: zips to upload (not committed).

## Update

```sh
./sync.sh            # or ./sync.sh ponytail
git diff --stat      # read what changed: skills run scripts on this machine
git commit -am "sync upstream"
```

Then upload the changed `dist/<name>.zip` in claude.ai (Customize → Skills/Plugins), replacing the old one.

## Add one

Add a line to `sources.txt` and run `./sync.sh <name>`. For your own skill: line with `-`, put files in `skills/<name>/`.

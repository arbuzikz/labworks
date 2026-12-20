# Linux Lab Scripts

Laboratory works for the course "System Programming and Operating System Administration".

```
count_files.sh              the script
.github/workflows/          syntax check (Lab 3)
```

## Lab 2-3: Bash script and Git

### Description

`count_files.sh` started as the script from the lab instructions: it counted regular files directly in `/etc`. I then extended it:

- the directory is taken from the first argument, `/etc` is the default;
- `-e EXT` counts only files with the extension `EXT` (written with or without the dot);
- `-r` counts recursively in all subdirectories, without it only the directory itself is checked;
- the total size of the counted files is shown in bytes and in human-readable form (`numfmt`).

Changes compared to the lab instructions:

- `find -mindepth 1` is used instead of subtracting 1 from the number of directories. `find` always prints the start directory itself, and `-mindepth 1` skips it.
- Objects are counted with `find ... -printf '.' | wc -c` instead of `wc -l`. A file name can contain a newline, so `wc -l` could count one file twice.
- The options are parsed with `getopts`. Wrong options and a missing value for `-e` end with exit code 2.

### Usage

```bash
./count_files.sh                 # /etc without subdirectories
./count_files.sh -e conf /etc    # only *.conf
./count_files.sh -r /var/log     # recursively, with total size
```

### Git: commits, branch and merge

The new options were written in the branch `feature/options`, which was merged into `main` with `git merge --no-ff`. That way the merge commit stays in the history.

```bash
git log --oneline --graph --all
git diff feature/options~2 feature/options -- count_files.sh   # what the branch changed in the script
git show --stat feature/options                                 # last commit of the branch with changed files
```

### GitHub Actions: syntax check

`.github/workflows/syntax-check.yml` runs on every push and pull request. It finds all `*.sh` files in the repository and checks each one with `bash -n`, which reads a script without running it. The job fails if at least one file has a syntax error.

## Author

Mykola Shumar, group PI-241

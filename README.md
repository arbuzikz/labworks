# Linux Lab Scripts

Laboratory works for the course "System Programming and Operating System Administration".

```
count_files.sh              the script (version 2.0)
count-files.conf            configuration file, installed to /etc/count-files.conf
count_files.1               man page
packaging/rpm/              spec file (Lab 4)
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

## Lab 4: RPM package

### Description

The script is packaged as `count-files` with the spec file `packaging/rpm/count-files.spec`. After installation it works as the `count_files` command. Version 1.0 had only the script. Version 2.0 adds:

- the configuration file `/etc/count-files.conf` with `DEFAULT_DIR`, `RECURSIVE` and `TOP`. It is marked `%config(noreplace)`, so an upgrade does not overwrite user changes;
- the man page `count_files(1)`;
- new options: `-t N` (N largest files), `-q` (only the number, useful in scripts and tests), `-V` (version) and `-h` (help);
- `%pre`: shows whether the package is installed for the first time or upgraded (`$1` is 1 or 2);
- `%post`: updates the man database with `mandb`, prints a hint after the first installation and the new version after an upgrade.

Priority of settings: command-line options, then the configuration file, then the defaults in the script. Another configuration file can be given in `COUNT_FILES_CONF`.

Changes compared to the lab instructions:

- Ubuntu has no `rpm-build` and `rpmdevtools` packages: `rpmbuild` comes with the `rpm` package, and `rpmdev-setuptree` is replaced with `mkdir -p ~/rpmbuild/{BUILD,RPMS,SOURCES,SPECS,SRPMS}`.
- On Ubuntu `rpm -ivh` needs `--nodeps`: `bash` and the other dependencies are installed by dpkg, and the RPM database does not know about them.
- `%` in `%changelog` must be written as `%%`, otherwise rpmbuild tries to expand it as a macro.

### Build

```bash
sudo apt install rpm
mkdir -p ~/rpmbuild/{BUILD,RPMS,SOURCES,SPECS,SRPMS}
mkdir -p ~/rpmbuild/SOURCES/count-files-2.0
cp count_files.sh count-files.conf count_files.1 ~/rpmbuild/SOURCES/count-files-2.0/
cd ~/rpmbuild/SOURCES && tar czvf count-files-2.0.tar.gz count-files-2.0
cp packaging/rpm/count-files.spec ~/rpmbuild/SPECS/
rpmbuild -ba ~/rpmbuild/SPECS/count-files.spec
```

```bash
rpm -qip ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm   # package info
rpm -qlp ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm   # files
rpm -qp --scripts ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm
```

### Install, upgrade, remove

```bash
sudo rpm -ivh --nodeps ~/rpmbuild/RPMS/noarch/count-files-1.0-1.noarch.rpm
sudo rpm -Uvh --nodeps ~/rpmbuild/RPMS/noarch/count-files-2.0-1.noarch.rpm
count_files -r -t 3 /etc
man count_files
sudo rpm -e count-files
```

## Author

Mykola Shumar, group PI-241

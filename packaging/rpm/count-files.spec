%{!?pkg_version:%global pkg_version 2.0}
%{!?pkg_release:%global pkg_release 1}

Name:           count-files
Version:        %{pkg_version}
Release:        %{pkg_release}%{?dist}
Summary:        Show statistics about files in a directory

License:        MIT
URL:            https://github.com/arbuzikz/linux-lab-scripts
Source0:        %{name}-%{version}.tar.gz
BuildArch:      noarch

Requires:       bash
Requires:       coreutils
Requires:       findutils
Requires:       gawk
Requires:       sed

%description
count_files counts regular files, directories and symbolic links in a
directory (/etc by default). It can count recursively, count only files
with a given extension and show the total size and the largest files.
The default directory and options are set in /etc/count-files.conf.

%prep
%setup -q

%build

%install
install -D -m 755 count_files.sh %{buildroot}%{_bindir}/count_files
install -D -m 644 count-files.conf %{buildroot}%{_sysconfdir}/count-files.conf
install -D -m 644 count_files.1 %{buildroot}%{_mandir}/man1/count_files.1

%pre
if [ "$1" -ge 2 ]; then
    echo "count-files: оновлення до версії %{version}-%{release}"
else
    echo "count-files: встановлення версії %{version}-%{release}"
fi

%post
if command -v mandb >/dev/null 2>&1; then
    mandb -q >/dev/null 2>&1 || :
fi
if [ "$1" -eq 1 ]; then
    echo "count-files встановлено: count_files -h, man count_files"
    echo "Налаштування: %{_sysconfdir}/count-files.conf"
else
    echo "count-files оновлено до версії %{version}-%{release}"
fi

%files
%{_bindir}/count_files
%config(noreplace) %{_sysconfdir}/count-files.conf
%{_mandir}/man1/count_files.1*

%changelog
* Sun Dec 20 2026 Mykola Shumar <mykola_user_username@stu.cn.ua> - 2.0-1
- Configuration file /etc/count-files.conf (DEFAULT_DIR, RECURSIVE, TOP)
- Man page count_files(1)
- New options: -t (largest files), -q (only the number), -V, -h
- %%pre and %%post scriptlets

* Sun Dec 20 2026 Mykola Shumar <mykola_user_username@stu.cn.ua> - 1.0-1
- Initial package release

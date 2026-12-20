pipeline {
    agent { label 'docker' }

    environment {
        PACKAGE_NAME = 'count-files'
        PACKAGE_VERSION = '2.0'
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                sh 'ls -la'
            }
        }

        stage('Test Script') {
            steps {
                sh 'chmod +x count_files.sh'
                sh 'bash -n count_files.sh'
                sh './count_files.sh'
            }
        }

        stage('Build RPM') {
            agent {
                docker {
                    image 'fedora:latest'
                    args '-u root'
                    reuseNode true
                }
            }
            steps {
                sh '''
                    dnf install -y rpm-build
                    top=$WORKSPACE/build/rpm
                    src=$PACKAGE_NAME-$PACKAGE_VERSION
                    mkdir -p "$top/SOURCES" "$top/src/$src"
                    cp count_files.sh count-files.conf count_files.1 "$top/src/$src/"
                    tar -czf "$top/SOURCES/$src.tar.gz" -C "$top/src" "$src"
                    rpmbuild -bb packaging/rpm/count-files.spec --define "_topdir $top"
                    cp "$top"/RPMS/noarch/*.rpm .
                '''
            }
            post {
                always {
                    sh 'chown -R "$(stat -c %u:%g "$WORKSPACE")" "$WORKSPACE"'
                }
            }
        }

        stage('Build DEB') {
            agent {
                docker {
                    image 'ubuntu:latest'
                    args '-u root'
                    reuseNode true
                }
            }
            steps {
                sh '''
                    apt-get update
                    DEBIAN_FRONTEND=noninteractive apt-get install -y build-essential debhelper
                    dir=build/deb/$PACKAGE_NAME-$PACKAGE_VERSION
                    mkdir -p "$dir"
                    cp count_files.sh count-files.conf count_files.1 "$dir/"
                    cp -r packaging/deb/debian "$dir/"
                    (cd "$dir" && dpkg-buildpackage -us -uc -b)
                    cp build/deb/*.deb .
                '''
            }
            post {
                always {
                    sh 'chown -R "$(stat -c %u:%g "$WORKSPACE")" "$WORKSPACE"'
                }
            }
        }

        stage('Test RPM Installation') {
            agent {
                docker {
                    image 'oraclelinux:8'
                    args '-u root'
                    reuseNode true
                }
            }
            steps {
                sh '''
                    dnf install -y ${PACKAGE_NAME}-*.rpm
                    count_files
                    rpm -e ${PACKAGE_NAME}
                '''
            }
        }

        stage('Test DEB Installation') {
            agent {
                docker {
                    image 'ubuntu:latest'
                    args '-u root'
                    reuseNode true
                }
            }
            steps {
                sh '''
                    apt-get update
                    apt-get install -y ./${PACKAGE_NAME}_*.deb
                    count_files
                    apt-get remove -y ${PACKAGE_NAME}
                '''
            }
        }
    }

    post {
        success {
            archiveArtifacts artifacts: '*.rpm, *.deb'
            echo 'Build completed successfully!'
        }
        failure {
            echo 'Build failed!'
        }
        cleanup {
            cleanWs()
        }
    }
}

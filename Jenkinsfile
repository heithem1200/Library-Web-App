pipeline {
    agent any

    environment {
        PATH = "/opt/homebrew/bin:/usr/local/bin:${env.PATH}"
    }

    stages {
        stage('Checkout') {
            steps {
                echo '--- Etape 1 : Checkout ---'
                checkout scm
            }
        }

        stage('Setup') {
            steps {
                echo '--- Etape 2 : Setup & Clean ---'
                sh 'docker compose version'
                sh 'docker compose down --volumes --remove-orphans || true'
                sh 'docker rm -f library-frontend library-backend library-mongo || true'
            }
        }

        stage('Build') {
            steps {
                echo '--- Etape 3 : Build Images ---'
                sh 'docker compose build'
            }
        }

        stage('Run (Docker)') {
            steps {
                echo '--- Etape 4 : Run Containers ---'
                sh 'docker compose up -d'
            }
        }

        stage('Smoke Test') {
            steps {
                echo '--- Etape 5 : Smoke Tests ---'
                sh '''
                    for i in $(seq 1 30); do
                        if curl -sf http://localhost:8001/api/health > /dev/null && curl -sf http://localhost:3001 > /dev/null; then
                            echo "Smoke tests OK : les ports 8001 et 3001 repondent"
                            exit 0
                        fi
                        echo "En attente des services..."
                        sleep 3
                    done
                    echo "Smoke tests KO"
                    exit 1
                '''
            }
        }

        stage('Archive') {
            steps {
                echo '--- Etape 6 : Archiving Logs ---'
                sh 'docker compose logs backend > backend.log || true'
                sh 'docker compose logs frontend > frontend.log || true'
                sh 'docker compose logs mongo > mongo.log || true'
                archiveArtifacts artifacts: '*.log', allowEmptyArchive: true
            }
        }
    }
}

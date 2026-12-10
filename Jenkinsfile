// Jenkins equivalent of the GitHub Actions pipeline.
// Requires an agent with Docker installed (label: docker).
pipeline {
    agent { label 'docker' }

    options {
        timeout(time: 20, unit: 'MINUTES')
        disableConcurrentBuilds()
    }

    environment {
        IMAGE = "devops-lab:${env.GIT_COMMIT?.take(7) ?: 'local'}"
    }

    stages {
        stage('Test') {
            agent {
                docker {
                    image 'node:22-alpine'
                    reuseNode true
                }
            }
            steps {
                sh 'npm ci'
                sh 'npm test'
            }
        }

        stage('Build') {
            steps {
                sh 'docker build -t "$IMAGE" .'
            }
        }

        stage('Scan') {
            steps {
                sh '''
                  docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
                    aquasec/trivy:latest image --severity CRITICAL,HIGH \
                    --ignore-unfixed --exit-code 1 "$IMAGE"
                '''
            }
        }

        stage('Deploy') {
            when { branch 'main' }
            steps {
                echo "Deployment is GitOps-driven: Argo CD syncs k8s/overlays/dev."
            }
        }
    }

    post {
        always { cleanWs() }
    }
}

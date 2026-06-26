# AWS CodeArtifact: a private package registry acting as an UPSTREAM PROXY in
# front of public PyPI. Every pip install flows through here, which caches the
# exact versions -> reproducible, auditable supply chain.

resource "aws_codeartifact_domain" "this" {
  domain = "${var.project}-domain"
}

# Internal repo wired straight to public PyPI (the caching proxy layer).
resource "aws_codeartifact_repository" "pypi_store" {
  repository = "pypi-store"
  domain     = aws_codeartifact_domain.this.domain

  external_connections {
    external_connection_name = "public:pypi"
  }
}

# The repo CodeBuild authenticates to; upstream = pypi-store, so a miss fetches
# (and caches) from PyPI transparently.
resource "aws_codeartifact_repository" "pypi" {
  repository = "${var.project}-pypi"
  domain     = aws_codeartifact_domain.this.domain

  upstream {
    repository_name = aws_codeartifact_repository.pypi_store.repository
  }
}

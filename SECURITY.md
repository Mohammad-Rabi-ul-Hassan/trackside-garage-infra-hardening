\# Security Policy



\## Supported Versions



| Version | Supported |

| ------- | --------- |

| `main`  | Yes       |



\## Infrastructure Hardening Baseline



This blueprint applies defense-in-depth across trackside-to-factory infrastructure:



\- \*\*Network Isolation:\*\* Sensitive VLANs (`garage-telemetry`, `engineering`, `factory-dmz`) run on internal-only bridges with no default internet gateway; `guest-media` is isolated from all RFC1918 subnets.

\- \*\*Least-Privilege Containers:\*\* All images execute as locked non-root system users on read-only root filesystems with all Linux capabilities dropped and `no-new-privileges` enabled.

\- \*\*Secret Hygiene:\*\* Runtime tokens are generated ephemerally and mounted read-only; Terraform state files, `.tfvars`, and `secrets/` are excluded from version control and enforced via Gitleaks in CI.

\- \*\*Continuous Verification:\*\* Pull requests and commits to `main` must pass Gitleaks, Bandit, Semgrep, Trivy (IaC and image scans), and `terraform validate`.



\## Operational Notes



\- \*\*Local vs. Production Secrets:\*\* Local Terraform execution writes the ephemeral secret to `secrets/pitwall\_token` (gitignored). In production circuits, inject runtime tokens through HashiCorp Vault, AWS Secrets Manager, or Kubernetes External Secrets with short-lived rotation.

\- \*\*State Security:\*\* Never commit `terraform.tfstate` to Git; production deployments should use an encrypted remote backend (e.g., S3 + KMS + state locking).



\## Reporting a Vulnerability



If you discover a segmentation bypass, IaC misconfiguration, container escape vector, or detection gap:



1\. Do \*\*not\*\* open a public GitHub issue with exploit details.

2\. Submit a private report via the repository's \*\*Security\*\* tab (\*\*Report a vulnerability\*\* / GitHub Security Advisories).

3\. Include affected manifest paths, reproduction steps, and expected vs. actual behavior.



Reports are acknowledged within 72 hours, and confirmed issues are patched before public disclosure.


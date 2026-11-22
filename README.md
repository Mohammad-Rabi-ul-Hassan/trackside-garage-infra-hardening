\# Trackside Garage Infra Hardening



An Infrastructure-as-Code (IaC) Cloud \& Network SecOps blueprint modeling a segmented Formula 1 "pop-up" trackside garage environment deployed across 24 circuits per season and linked back to a factory cloud DMZ. Built with \*\*Terraform\*\*, \*\*hardened Alpine containers\*\*, \*\*Kubernetes `NetworkPolicy`\*\*, \*\*Wazuh \& Splunk detections\*\*, and an automated \*\*GitHub Actions DevSecOps pipeline\*\*.



\## Architecture



```mermaid

flowchart LR

&#x20;   subgraph Garage\["Trackside Pop-Up Garage (Circuit Deployment)"]

&#x20;       Guest\["Guest / Media VLAN<br/>172.30.30.0/24<br/>(Internet Egress Only)"]

&#x20;       Eng\["Engineering Laptops VLAN<br/>172.30.20.0/24<br/>(Internal Only)"]

&#x20;       Telem\["Garage Telemetry Collector<br/>172.30.10.10<br/>(Non-Root · Read-Only · No Internet)"]

&#x20;   end



&#x20;   subgraph Factory\["Factory Cloud Environment"]

&#x20;       DMZ\["Factory Cloud Ingest DMZ<br/>172.30.40.10<br/>(Internal Only)"]

&#x20;   end



&#x20;   SIEM\["Wazuh / Splunk SIEM<br/>(JSON Audit + Netfilter Drops)"]



&#x20;   Guest -. "BLOCKED (Cross-VLAN)" .-x Telem

&#x20;   Guest -. "BLOCKED (Direct DMZ)" .-x DMZ

&#x20;   Eng -->|"ALLOWED: TCP :8080<br/>Runtime Token Auth"| Telem

&#x20;   Eng -. "BLOCKED (Gateway Bypass)" .-x DMZ

&#x20;   Telem -->|"ALLOWED: TCP :8080<br/>Factory Uplink"| DMZ

&#x20;   Telem -->|"Structured JSON Logs"| SIEM

&#x20;   DMZ -->|"Structured JSON Logs"| SIEM

```



\## Network Segmentation Policy



| Source Zone | Destination Zone | Policy | Enforcement |

| :--- | :--- | :--- | :--- |

| Guest / Media (`172.30.30.0/24`) | Garage Telemetry (`172.30.10.0/24`) | \*\*DENY\*\* | Isolated Docker bridge + K8s `NetworkPolicy` |

| Guest / Media (`172.30.30.0/24`) | Factory DMZ (`172.30.40.0/24`) | \*\*DENY\*\* | Isolated Docker bridge + K8s `NetworkPolicy` |

| Engineering (`172.30.20.0/24`) | Garage Telemetry (`172.30.20.20:8080`) | \*\*ALLOW\*\* | Authenticated via runtime secret (`X-PitWall-Token`) |

| Engineering (`172.30.20.0/24`) | Factory DMZ (`172.30.40.10`) | \*\*DENY\*\* | No shared route; forces traffic through collector |

| Garage Telemetry (`172.30.10.0/24`) | Public Internet (`0.0.0.0/0`) | \*\*DENY\*\* | `internal = true` Docker bridge (zero default gateway) |

| Garage Telemetry (`172.30.40.20`) | Factory DMZ (`172.30.40.10:8080`) | \*\*ALLOW\*\* | Dedicated factory uplink bridge |



\## Security Hardening Controls



\- \*\*Container Runtime Hardening:\*\* Non-root Alpine images (`UID 10001` / `10002`, `/sbin/nologin`), `read\_only = true` root filesystems, `cap\_drop = \["ALL"]`, `no-new-privileges:true`, `noexec,nosuid` `/tmp` mounts, and hard CPU/RAM caps (`64–128 MB`).

\- \*\*Zero Hardcoded Credentials:\*\* Ephemeral 32-byte tokens are generated at apply time via `hashicorp/random` and mounted read-only at `/run/secrets/pitwall\_token` (excluded from Git via `.gitignore`).

\- \*\*Kubernetes Defense-in-Depth (`k8s/`):\*\* Enforces the `restricted` Pod Security Standard across all four namespaces alongside default-deny `NetworkPolicy` manifests.

\- \*\*SIEM Lateral-Movement Detections (`detections/`):\*\*

&#x20; - \*\*Wazuh (`detections/wazuh/f1\_lateral\_movement\_rules.xml`):\*\* MITRE ATT\&CK-mapped rules (`T1021`, `T1046`, `T1078`, `T1110`, `T1210`) for unauthorized telemetry probes, token brute-forcing, and cross-VLAN drops.

&#x20; - \*\*Splunk (`detections/splunk/lateral\_movement\_detections.spl`):\*\* SPL queries for cross-VLAN lateral movement, failed-auth bursts, and container hardening drift (`uid != 10001` or writable rootfs).

\- \*\*DevSecOps CI/CD (`.github/workflows/devsecops.yml`):\*\* Automated Gitleaks, Bandit, Semgrep, Trivy (IaC + built container images), and `terraform fmt` / `validate` checks on every commit.



\## Reproducible Local Deployment



\### Prerequisites

\- Docker Desktop (Engine running)

\- Terraform `>= 1.6.0`

\- PowerShell (Windows) or Bash



\### 1. Provision the Segmented Garage

```powershell

cd terraform

terraform init

terraform validate

terraform apply -auto-approve

```



\### 2. Run the Automated Lateral-Movement \& Hardening Suite

From the repository root:

```powershell

powershell -ExecutionPolicy Bypass -File .\\scripts\\verify\_segmentation.ps1

```



Expected output: \*\*8/8 checks passing\*\*, verifying blocked Guest-to-Garage pivoting, blocked Engineering-to-Factory bypasses, HTTP `403` unauthenticated rejection, HTTP `200` runtime-token authorization (`uid=10001`, `rootfs\_readonly=true`), blocked internet egress, and kernel-enforced read-only filesystem immutability.



\### 3. Inspect Structured JSON SIEM Audit Logs

```powershell

docker logs f1-garage-telemetry --tail 10

```



\### 4. Tear Down

```powershell

cd terraform

terraform destroy -auto-approve

```



\## Kubernetes Deployment (Optional Cluster Target)

```bash

kubectl apply -f k8s/namespaces.yaml

kubectl apply -f k8s/network-policies.yaml

kubectl create secret generic pitwall-runtime-secret \\

&#x20; -n garage-telemetry \\

&#x20; --from-literal=pitwall\_token="$(openssl rand -hex 32)"

kubectl apply -f k8s/telemetry-deployment.yaml

```


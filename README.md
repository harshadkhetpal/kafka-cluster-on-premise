## On-Prem Kafka & ZooKeeper Cluster (3 Brokers, 1 Ensemble Member)

This repository contains a production-ready Ansible automation stack for standing up an on-premises Apache Kafka cluster made of three broker nodes and a single ZooKeeper node. The layout, configuration defaults, and deployment patterns follow common enterprise standards: hardened system limits, TLS + SASL security, systemd-managed services, JMX monitoring hooks, and a clearly separated inventory/roles structure.

### Topology
- `kafka1`, `kafka2`, `kafka3`: Kafka brokers with PLAINTEXT (intra-maintenance), internal TLS/SASL, and external TLS/SASL listeners.
- `zookeeper1`: Dedicated ZooKeeper node supporting the Kafka quorum (can be extended to 3 nodes if required).

### Repository Layout
- `ansible/ansible.cfg` – Project-level Ansible defaults.
- `ansible/inventory/hosts.ini` – Sample static inventory mapping each node.
- `ansible/inventory/host_vars/` – Host-specific overrides (broker IDs, advertised addresses).
- `ansible/group_vars/` – Cluster-wide defaults for Kafka, ZooKeeper, and common settings.
- `ansible/playbooks/` – Entry playbooks (`site.yml`, `kafka.yml`, `zookeeper.yml`).
- `ansible/roles/` – Hardened roles for `common`, `kafka`, and `zookeeper` provisioning.
- `ansible/scripts/generate_tls_artifacts.sh` – Helper to bootstrap TLS/keystore material.

### Prerequisites
- Control node with Ansible ≥ 2.15, Python ≥ 3.9, and access to target hosts via SSH.
- Target hosts running Debian/Ubuntu-compatible OS with outbound internet access to Apache mirrors (or provide internal mirrors and override `*_download_url`).
- System packages `openssl` and `keytool` (part of OpenJDK) for certificate creation.

### Quick Start
1. **Populate Inventory:** Update `ansible/inventory/hosts.ini` (and corresponding `host_vars/*`) with real management IPs/FQDNs.
2. **Secure Secrets:** Replace the placeholder passwords in `ansible/group_vars/kafka.yml` with Ansible Vault variables (e.g. run `ansible-vault edit ansible/group_vars/kafka.yml`).
3. **Generate Certificates:**
   ```bash
   cd ansible
   chmod +x scripts/generate_tls_artifacts.sh
   ./scripts/generate_tls_artifacts.sh ./tls example.com
   ```
   Distribute the generated keystore/truststore files to each host (or upload via Ansible `copy` tasks) and align the paths in `kafka_ssl_*` variables if you use custom locations.
4. **Run Full Cluster Provisioning:**
   ```bash
   cd ansible
   ansible-playbook playbooks/site.yml
   ```
   Use `-l kafka1` or the specialized `kafka.yml`/`zookeeper.yml` playbooks for targeted runs.

### Operational Notes
- **Systemd Services:** `kafka` and `zookeeper` units are installed, enabled, and wired to `/etc/default/{kafka,zookeeper}` for JVM tuning.
- **Security:** TLS is mandatory on inter-broker and external listeners by default, with SASL/SCRAM providing authentication. Adjust or disable via `group_vars/kafka.yml` if required.
- **Monitoring:** JMX exporter is shipped and bound to port `7071`; integrate with Prometheus by scraping each broker at `http://<broker>:7071/metrics`.
- **Scaling:** Add more brokers by appending host definitions in `inventory/hosts.ini`, creating matching `host_vars`, and re-running the playbook. Increase ZooKeeper quorum size by expanding `zookeeper` group and `zookeeper_servers` list.
- **Upgrades:** Change `kafka_version` / `zookeeper_version` values in `group_vars/all.yml` to roll out newer releases.

### Testing & Validation
- After deployment, validate ZooKeeper: `echo srvr | nc zookeeper1 2181`.
- Validate Kafka brokers: `kafka-broker-api-versions --bootstrap-server kafka1.example.com:9094 --command-config client.properties` (ensure the client uses TLS/SASL properties).
- Confirm monitoring: `curl http://kafka1.example.com:7071/metrics | head`.

### Next Steps & Customisation
- Integrate with enterprise secrets management for keystore/credential distribution.
- Add automation to provision SCRAM credentials (`kafka-configs.sh --alter --entity-type users`).
- Wire into CI/CD pipelines to lint (`ansible-lint`) and smoke-test (`molecule`) these roles before production rollouts.

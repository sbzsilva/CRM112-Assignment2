# CRM112 - Assignment 2: Elasticsearch & Kibana Deployment

This document outlines the connection details, setup commands, and credentials generated for the Elasticsearch and Kibana environment.

## 1. Deployment Information

* **Elasticsearch URL:** `https://<IP>:9200`
* **Kibana URL:** `http://<IP>:5601`
* **SSH Access:**
    ```bash
    ssh -i CRM112-Assignment2.pem ec2-user@<IP>
    ```

---

## 2. Initial Setup & Credentials

After deploying the infrastructure via Terraform, the following steps were executed inside the server to secure the environment and link Kibana to Elasticsearch.

### Step A: Reset 'elastic' Superuser Password
We generated a new password for the default admin user.

**Command:**
```bash
sudo /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic

```

**Output:**

> Password for the [elastic] user successfully reset.
> **New value:** `<password>`

### Step B: Generate Kibana Enrollment Token

This token is required to link the Kibana dashboard to the Elasticsearch database securely.

**Command:**

```bash
sudo /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana

```

**Generated Token:**

```text
<long-enrollment-token-string>

```

### Step C: Generate Kibana Encryption Keys

To ensure saved objects, reports, and sessions are encrypted, we generated new 32-character keys.

**Command:**

```bash
cd /usr/share/kibana
sudo bin/kibana-encryption-keys generate

```

**Generated Keys:**
Add these lines to `/etc/kibana/kibana.yml` to persist configuration:

```yaml
xpack.encryptedSavedObjects.encryptionKey: <32-character-encryption-key>
xpack.reporting.encryptionKey: <32-character-encryption-key>
xpack.security.encryptionKey: <32-character-encryption-key>

```

---

## 3. Finalization Steps

1. **Open Kibana:** Navigate to `http://<IP>:5601`.
2. **Paste Enrollment Token:** Use the long token string generated in Step B.
3. **Get Verification Code:** If prompted for a 6-digit code, run:
```bash
sudo /usr/share/kibana/bin/kibana-verification-code

```


4. **Login:**
* **Username:** `elastic`
* **Password:** `<password>`



---

## 4. Troubleshooting

If the `kibana-verification-code` command fails or Kibana restarts, ensure the encryption keys from **Step C** have been added to the configuration file (`/etc/kibana/kibana.yml`) and the service restarted:

```bash
sudo systemctl restart kibana

```
#!/usr/bin/env bash
set -euo pipefail

# Generates TLS certificates and Java keystores for Kafka brokers and ZooKeeper.
# Usage: ./generate_tls_artifacts.sh <output_dir> <cluster_domain>
# Example: ./generate_tls_artifacts.sh ./artifacts example.com

OUTPUT_DIR=${1:-}
CLUSTER_DOMAIN=${2:-}

if [[ -z "$OUTPUT_DIR" || -z "$CLUSTER_DOMAIN" ]]; then
  echo "Usage: $0 <output_dir> <cluster_domain>" >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR/ca" "$OUTPUT_DIR/brokers" "$OUTPUT_DIR/truststore"

CA_KEY="$OUTPUT_DIR/ca/kafka-ca.key.pem"
CA_CERT="$OUTPUT_DIR/ca/kafka-ca.cert.pem"

if [[ ! -f "$CA_KEY" ]]; then
  openssl req -new -x509 -keyout "$CA_KEY" -out "$CA_CERT" -days 1095 -nodes -subj "/CN=Kafka-CA"
fi

create_broker_cert() {
  local broker_name=$1
  local password=$2

  local key_store="$OUTPUT_DIR/brokers/${broker_name}.keystore.jks"
  local trust_store="$OUTPUT_DIR/truststore/${broker_name}.truststore.jks"
  local csr_file="$OUTPUT_DIR/brokers/${broker_name}.csr"
  local signed_cert="$OUTPUT_DIR/brokers/${broker_name}.cert.pem"

  keytool -genkey -noprompt \
    -alias "$broker_name" \
    -dname "CN=${broker_name}, OU=Kafka, O=Example, L=Unknown, ST=Unknown, C=US" \
    -keystore "$key_store" \
    -keyalg RSA \
    -storepass "$password" \
    -keypass "$password"

  keytool -certreq -alias "$broker_name" -file "$csr_file" -keystore "$key_store" -storepass "$password"

  openssl x509 -req -in "$csr_file" -CA "$CA_CERT" -CAkey "$CA_KEY" -CAcreateserial -out "$signed_cert" -days 825 -sha256 \
    -extfile <(printf "subjectAltName=DNS:%s,DNS:%s.%s" "$broker_name" "$broker_name" "$CLUSTER_DOMAIN")

  keytool -importcert -noprompt -alias CARoot -file "$CA_CERT" -keystore "$key_store" -storepass "$password"
  keytool -importcert -noprompt -alias "$broker_name" -file "$signed_cert" -keystore "$key_store" -storepass "$password"

  keytool -importcert -noprompt -alias CARoot -file "$CA_CERT" -keystore "$trust_store" -storepass "$password"
}

read -rsp "Enter keystore/truststore password: " PASSWORD; echo

for broker in kafka1 kafka2 kafka3; do
  create_broker_cert "$broker" "$PASSWORD"
done

echo "Artifacts generated under $OUTPUT_DIR"

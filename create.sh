#!/bin/bash
set -e

# Variáveis
DOMAIN="betocarreromusicland.com.br"
WWW_DOMAIN="www.${DOMAIN}"
REDIRECT_TARGET="betocarrero.com.br"
REGION="us-east-1"
S3_WEBSITE_ZONE_ID="Z3AQBSTGFYJSTF"

echo "==> Criando Hosted Zone no Route 53..."
HZ_ID=$(aws route53 create-hosted-zone \
  --name "$DOMAIN" \
  --caller-reference "$(date +%s)" \
  --query "HostedZone.Id" \
  --output text)
HZ_ID=${HZ_ID##*/}
echo "Hosted Zone ID: $HZ_ID"

echo "==> Criando buckets S3..."
aws s3api create-bucket --bucket "$DOMAIN" --region "$REGION" || true
aws s3api create-bucket --bucket "$WWW_DOMAIN" --region "$REGION" || true

echo "==> Configurando redirect de website..."
aws s3api put-bucket-website \
  --bucket "$DOMAIN" \
  --website-configuration "{
    \"RedirectAllRequestsTo\": {
      \"HostName\": \"$REDIRECT_TARGET\",
      \"Protocol\": \"https\"
    }
  }"

aws s3api put-bucket-website \
  --bucket "$WWW_DOMAIN" \
  --website-configuration "{
    \"RedirectAllRequestsTo\": {
      \"HostName\": \"$REDIRECT_TARGET\",
      \"Protocol\": \"https\"
    }
  }"

ROOT_ENDPOINT="${DOMAIN}.s3-website-us-east-1.amazonaws.com"
WWW_ENDPOINT="${WWW_DOMAIN}.s3-website-us-east-1.amazonaws.com"

echo "==> Criando registros A (Alias) no Route 53..."
cat > route53-records.json <<EOF
{
  "Comment": "Alias para redirect S3",
  "Changes": [
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "$DOMAIN",
        "Type": "A",
        "AliasTarget": {
          "HostedZoneId": "$S3_WEBSITE_ZONE_ID",
          "DNSName": "$ROOT_ENDPOINT",
          "EvaluateTargetHealth": false
        }
      }
    },
    {
      "Action": "UPSERT",
      "ResourceRecordSet": {
        "Name": "$WWW_DOMAIN",
        "Type": "A",
        "AliasTarget": {
          "HostedZoneId": "$S3_WEBSITE_ZONE_ID",
          "DNSName": "$WWW_ENDPOINT",
          "EvaluateTargetHealth": false
        }
      }
    }
  ]
}
EOF

aws route53 change-resource-record-sets \
  --hosted-zone-id "$HZ_ID" \
  --change-batch file://route53-records.json

echo "✅ Script finalizado com sucesso!"
echo "👉 Atualize os NS no registrador do domínio para propagar a Hosted Zone."


"""Cria a tabela do volunteer-service no DynamoDB Local (usado só no docker-compose)."""
import os
import sys
import time

import boto3
from botocore.exceptions import BotoCoreError, ClientError

TABLE = os.environ["AWS_DYNAMODB_TABLE"]
client = boto3.client("dynamodb", region_name=os.environ.get("AWS_REGION", "us-east-1"))

for attempt in range(1, 31):
    try:
        client.create_table(
            TableName=TABLE,
            KeySchema=[{"AttributeName": "volunteer_id", "KeyType": "HASH"}],
            AttributeDefinitions=[{"AttributeName": "volunteer_id", "AttributeType": "S"}],
            BillingMode="PAY_PER_REQUEST",
        )
        print(f"Tabela {TABLE} criada.")
        break
    except ClientError as error:
        if error.response["Error"]["Code"] == "ResourceInUseException":
            print(f"Tabela {TABLE} já existe.")
            break
        raise
    except BotoCoreError as error:
        print(f"DynamoDB Local indisponível (tentativa {attempt}/30): {error}")
        time.sleep(2)
else:
    sys.exit("DynamoDB Local não respondeu a tempo.")

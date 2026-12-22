#!/usr/bin/env python3
"""Inspeciona e envia a versão iOS para revisão pela API do App Store Connect.

Operações:
  inspect  somente leitura: build, versão, submissões de revisão e IAP.
  submit   exige --confirm "SUBMIT <versão> (<build>)" idêntico, build VALID e nenhuma
           outra submissão em WAITING_FOR_REVIEW / IN_REVIEW.

Credenciais vêm de variáveis de ambiente (nunca de arquivo do repositório):
  APPLE_API_KEY_P8, APPLE_API_KEY_ID, APPLE_API_ISSUER_ID
"""
from __future__ import annotations

import argparse
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

import jwt  # PyJWT + cryptography

APP_ID = "6813681353"
API = "https://api.appstoreconnect.apple.com"
ACTIVE_STATES = {"WAITING_FOR_REVIEW", "IN_REVIEW"}


def token() -> str:
    now = int(time.time())
    return jwt.encode(
        {"iss": os.environ["APPLE_API_ISSUER_ID"], "iat": now, "exp": now + 15 * 60, "aud": "appstoreconnect-v1"},
        os.environ["APPLE_API_KEY_P8"],
        algorithm="ES256",
        headers={"kid": os.environ["APPLE_API_KEY_ID"], "typ": "JWT"},
    )


def call(method: str, path: str, params: dict | None = None, body: dict | None = None) -> dict:
    url = API + path
    if params:
        url += "?" + urllib.parse.urlencode(params)
    data = json.dumps(body).encode() if body is not None else None
    request = urllib.request.Request(url, data=data, method=method)
    request.add_header("Authorization", f"Bearer {token()}")
    if data is not None:
        request.add_header("Content-Type", "application/json")
    try:
        with urllib.request.urlopen(request, timeout=60) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as error:
        detail = error.read().decode(errors="replace")[:2000]
        raise SystemExit(f"HTTP {error.code} em {method} {path}: {detail}")


def find_version(version: str) -> dict:
    result = call("GET", f"/v1/apps/{APP_ID}/appStoreVersions", {"filter[versionString]": version, "filter[platform]": "IOS"})
    versions = result.get("data", [])
    if not versions:
        raise SystemExit(f"Versão {version} não encontrada no App Store Connect.")
    return versions[0]


def find_build(build: str, version: str) -> dict | None:
    result = call("GET", "/v1/builds", {"filter[app]": APP_ID, "filter[version]": build, "filter[preReleaseVersion.version]": version, "limit": "5"})
    builds = result.get("data", [])
    return builds[0] if builds else None


def submissions() -> list[dict]:
    return call("GET", f"/v1/apps/{APP_ID}/reviewSubmissions", {"filter[platform]": "IOS", "limit": "20"}).get("data", [])


def submission_items(submission_id: str) -> list[dict]:
    return call("GET", f"/v1/reviewSubmissions/{submission_id}/items").get("data", [])


def print_inspection(version: str, build: str) -> None:
    version_data = find_version(version)
    attrs = version_data["attributes"]
    print(f"Versão {attrs.get('versionString')}: appStoreState={attrs.get('appStoreState')} appVersionState={attrs.get('appVersionState')} releaseType={attrs.get('releaseType')}")
    current = call("GET", f"/v1/appStoreVersions/{version_data['id']}/build").get("data")
    print("Build ligado à versão:", (current or {}).get("attributes", {}).get("version"), (current or {}).get("attributes", {}).get("processingState"))

    build_data = find_build(build, version)
    if build_data:
        b = build_data["attributes"]
        print(f"Build {build}: processingState={b.get('processingState')} expired={b.get('expired')} uploadedDate={b.get('uploadedDate')}")
    else:
        print(f"Build {build}: ainda não aparece no App Store Connect.")

    for item in submissions():
        a = item["attributes"]
        print(f"Submissão {item['id']}: state={a.get('state')} submittedDate={a.get('submittedDate')}")
        for sub_item in submission_items(item["id"]):
            sa = sub_item["attributes"]
            print(f"  item {sub_item['id']}: state={sa.get('state')} resolved={sa.get('resolved')}")

    iaps = call("GET", f"/v1/apps/{APP_ID}/inAppPurchasesV2", {"limit": "20"}).get("data", [])
    for iap in iaps:
        a = iap["attributes"]
        print(f"IAP {a.get('productId')}: state={a.get('state')} type={a.get('inAppPurchaseType')}")
    if not iaps:
        print("Nenhum IAP encontrado.")


def wait_valid(build: str, version: str, minutes: int = 25) -> dict:
    deadline = time.time() + minutes * 60
    while True:
        build_data = find_build(build, version)
        state = build_data["attributes"].get("processingState") if build_data else "AUSENTE"
        print(f"Build {build}: {state}", flush=True)
        if state == "VALID":
            return build_data
        if state in {"INVALID", "FAILED"} or time.time() > deadline:
            raise SystemExit(f"Build {build} não ficou VALID (estado: {state}).")
        time.sleep(30)


def submit(version: str, build: str) -> None:
    all_submissions = submissions()
    active = [s for s in all_submissions if s["attributes"].get("state") in ACTIVE_STATES]
    if active:
        raise SystemExit("Another App Store review submission is active: " + ", ".join(f"{s['id']}={s['attributes']['state']}" for s in active))

    build_data = wait_valid(build, version)
    if build_data["attributes"].get("usesNonExemptEncryption") is None:
        # O app é offline e só usa criptografia do sistema (StoreKit): declaração "sem criptografia não isenta".
        call("PATCH", f"/v1/builds/{build_data['id']}", body={"data": {"type": "builds", "id": build_data["id"], "attributes": {"usesNonExemptEncryption": False}}})
        print(f"Build {build}: conformidade de exportação declarada (usesNonExemptEncryption=false).")
    version_data = find_version(version)
    version_id = version_data["id"]

    call("PATCH", f"/v1/appStoreVersions/{version_id}/relationships/build", body={"data": {"type": "builds", "id": build_data["id"]}})
    print(f"Build {build} ligado à versão {version}.")

    pending = [s for s in all_submissions if s["attributes"].get("state") in {"READY_FOR_REVIEW", "UNRESOLVED_ISSUES"}]
    if pending:
        submission_id = pending[0]["id"]
        print(f"Reaproveitando a submissão {submission_id} ({pending[0]['attributes']['state']}).")
        for item in submission_items(submission_id):
            if item["attributes"].get("state") == "REJECTED" and not item["attributes"].get("resolved"):
                call("PATCH", f"/v1/reviewSubmissionItems/{item['id']}", body={"data": {"type": "reviewSubmissionItems", "id": item["id"], "attributes": {"resolved": True}}})
                print(f"Item {item['id']} marcado como resolvido.")
        existing_versions = set()
        for i in submission_items(submission_id):
            try:
                linked = call("GET", f"/v1/reviewSubmissionItems/{i['id']}/appStoreVersion").get("data") or {}
            except SystemExit:
                continue  # item que não é a versão (por exemplo, o IAP)
            existing_versions.add(linked.get("id"))
        if version_id not in existing_versions:
            add_item(submission_id, version_id)
    else:
        created = call("POST", "/v1/reviewSubmissions", body={"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"}, "relationships": {"app": {"data": {"type": "apps", "id": APP_ID}}}}})
        submission_id = created["data"]["id"]
        print(f"Submissão {submission_id} criada.")
        add_item(submission_id, version_id)

    result = call("PATCH", f"/v1/reviewSubmissions/{submission_id}", body={"data": {"type": "reviewSubmissions", "id": submission_id, "attributes": {"submitted": True}}})
    print("Resultado: submitted_for_review, estado da submissão =", result["data"]["attributes"].get("state"))


def add_item(submission_id: str, version_id: str) -> None:
    call("POST", "/v1/reviewSubmissionItems", body={"data": {"type": "reviewSubmissionItems", "relationships": {
        "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": submission_id}},
        "appStoreVersion": {"data": {"type": "appStoreVersions", "id": version_id}},
    }}})
    print(f"Versão adicionada à submissão {submission_id}.")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("operation", choices=["inspect", "submit"])
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--confirm", default="")
    args = parser.parse_args()

    if args.operation == "inspect":
        print_inspection(args.version, args.build)
        return
    expected = f"SUBMIT {args.version} ({args.build})"
    if args.confirm != expected:
        raise SystemExit(f'Confirmação inválida. Use exatamente: "{expected}"')
    submit(args.version, args.build)


if __name__ == "__main__":
    sys.exit(main())

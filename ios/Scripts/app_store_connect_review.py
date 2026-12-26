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


def safe(path: str, params: dict | None = None):
    try:
        return call("GET", path, params)
    except SystemExit as error:
        print(f"  (falhou: {str(error)[:300]})")
        return {}


def diagnose(version: str) -> None:
    """Somente leitura: metadados que a revisão confere (notas, contato, URLs, IAP)."""
    version_data = find_version(version)
    vid = version_data["id"]
    a = version_data["attributes"]
    print(f"Versão {version}: state={a.get('appStoreState')} copyright={a.get('copyright')!r} releaseType={a.get('releaseType')}")
    detail = safe(f"/v1/appStoreVersions/{vid}/appStoreReviewDetail").get("data") or {}
    d = detail.get("attributes", {})
    print("ReviewDetail:", json.dumps({k: d.get(k) for k in ("contactFirstName", "contactLastName", "demoAccountRequired")}, ensure_ascii=False),
          "contactEmail?", bool(d.get("contactEmail")), "contactPhone?", bool(d.get("contactPhone")))
    print("Notas de revisão atuais:\n" + (d.get("notes") or "(vazio)") + "\n---")
    for loc in safe(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations").get("data", []):
        la = loc["attributes"]
        print(f"Localização {la.get('locale')}: supportUrl={la.get('supportUrl')!r} marketingUrl={la.get('marketingUrl')!r} keywords={la.get('keywords')!r}")
        print("  whatsNew:", (la.get("whatsNew") or "")[:400].replace("\n", " | "))
        print("  description:", (la.get("description") or "")[:600].replace("\n", " | "))
    for info in safe(f"/v1/apps/{APP_ID}/appInfos").get("data", []):
        ia = info["attributes"]
        print(f"AppInfo {info['id']}: state={ia.get('appStoreState') or ia.get('state')} ageRating={ia.get('appStoreAgeRating')}")
        for loc in safe(f"/v1/appInfos/{info['id']}/appInfoLocalizations").get("data", []):
            la = loc["attributes"]
            print(f"  {la.get('locale')}: name={la.get('name')!r} subtitle={la.get('subtitle')!r} privacyPolicyUrl={la.get('privacyPolicyUrl')!r}")
    for iap in safe(f"/v1/apps/{APP_ID}/inAppPurchasesV2", {"limit": "20"}).get("data", []):
        ia = iap["attributes"]
        print(f"IAP {ia.get('productId')}: name={ia.get('name')!r} state={ia.get('state')} reviewNote={ia.get('reviewNote')!r} familySharable={ia.get('familySharable')}")
        for loc in safe(f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseLocalizations").get("data", []):
            la = loc["attributes"]
            print(f"  loc {la.get('locale')}: name={la.get('name')!r} description={la.get('description')!r} state={la.get('state')}")
        shot = safe(f"/v2/inAppPurchases/{iap['id']}/appStoreReviewScreenshot").get("data") or {}
        print("  review screenshot:", (shot.get("attributes") or {}).get("assetDeliveryState"))
        avail = safe(f"/v2/inAppPurchases/{iap['id']}/iapPriceSchedule")
        print("  price schedule:", bool(avail.get("data")))
        av = safe(f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseAvailability").get("data") or {}
        print("  availability:", (av.get("attributes") or {}))
    for sub in submissions()[:2]:
        print("Submissão", sub["id"], json.dumps(sub["attributes"], ensure_ascii=False))
        for item in submission_items(sub["id"]):
            print("  item", json.dumps(item["attributes"], ensure_ascii=False), list((item.get("relationships") or {}).keys()))


SITE = "https://socialbot114-cell.github.io/mozart-musicas-ios/"
PRIVACY_URL = SITE + "privacidade.html"
IAP_PRODUCT = "musicapara.estudar.donation.r10"


def read_text(name: str) -> str:
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "store-kit", "asc")
    with open(os.path.join(base, name), encoding="utf-8") as handle:
        return handle.read().strip()


def patch(kind: str, path: str, obj_id: str, attributes: dict, label: str) -> None:
    call("PATCH", path, body={"data": {"type": kind, "id": obj_id, "attributes": attributes}})
    print(f"Atualizado: {label} -> {', '.join(attributes)}")


def update_metadata(version: str) -> None:
    """Atualiza metadados editáveis da versão em preparação/rejeitada. Não envia nada para revisão."""
    version_data = find_version(version)
    vid = version_data["id"]
    state = version_data["attributes"].get("appStoreState")
    if state in ACTIVE_STATES:
        raise SystemExit(f"Versão {version} está em {state}; metadados não são editáveis agora.")

    for info in call("GET", f"/v1/apps/{APP_ID}/appInfos").get("data", []):
        if info["attributes"].get("appStoreState") == "READY_FOR_SALE":
            continue
        for loc in call("GET", f"/v1/appInfos/{info['id']}/appInfoLocalizations").get("data", []):
            patch("appInfoLocalizations", f"/v1/appInfoLocalizations/{loc['id']}", loc["id"],
                  {"privacyPolicyUrl": PRIVACY_URL}, f"appInfo {loc['attributes'].get('locale')}")

    for loc in call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations").get("data", []):
        attrs = {"supportUrl": SITE, "marketingUrl": SITE, "whatsNew": read_text("whats_new_pt.txt")}
        if loc["attributes"].get("locale", "").startswith("pt"):
            attrs["description"] = read_text("description_pt.txt")
        patch("appStoreVersionLocalizations", f"/v1/appStoreVersionLocalizations/{loc['id']}", loc["id"], attrs,
              f"versão {loc['attributes'].get('locale')}")

    detail = call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail").get("data")
    notes = read_text("review_notes_en.txt")
    if len(notes) > 4000:
        raise SystemExit(f"Notas de revisão com {len(notes)} caracteres (máximo 4000).")
    patch("appStoreReviewDetails", f"/v1/appStoreReviewDetails/{detail['id']}", detail["id"],
          {"notes": notes, "demoAccountRequired": False}, "notas de revisão")

    for iap in call("GET", f"/v1/apps/{APP_ID}/inAppPurchasesV2", {"limit": "20"}).get("data", []):
        if iap["attributes"].get("productId") != IAP_PRODUCT:
            continue
        patch("inAppPurchases", f"/v2/inAppPurchases/{iap['id']}", iap["id"], {"reviewNote": (
            "Optional one-time tip to support the developer. Unlocks no content or features. "
            "Location: Biblioteca (Library) tab > \"Apoie o app\" > \"Contribuir\". "
            "\"Restaurar compra\" restores it.")}, "IAP reviewNote")
        for loc in call("GET", f"/v2/inAppPurchases/{iap['id']}/inAppPurchaseLocalizations").get("data", []):
            try:
                patch("inAppPurchaseLocalizations", f"/v1/inAppPurchaseLocalizations/{loc['id']}", loc["id"],
                      {"name": "Apoio ao app", "description": "Contribuição única e opcional ao desenvolvedor."},
                      f"IAP localização {loc['attributes'].get('locale')}")
            except SystemExit as error:
                # Nome/descrição do IAP ficam travados em alguns estados; editar pelo site se necessário.
                print(f"IAP localização não editável agora: {str(error)[:200]}")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("operation", choices=["inspect", "diagnose", "metadata", "submit"])
    parser.add_argument("--version", required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--confirm", default="")
    args = parser.parse_args()

    if args.operation == "inspect":
        print_inspection(args.version, args.build)
        return
    if args.operation == "diagnose":
        diagnose(args.version)
        return
    if args.operation == "metadata":
        update_metadata(args.version)
        return
    expected = f"SUBMIT {args.version} ({args.build})"
    if args.confirm != expected:
        raise SystemExit(f'Confirmação inválida. Use exatamente: "{expected}"')
    submit(args.version, args.build)


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Sets the App Store search fields only (subtitle and keywords) on the version
being prepared, without touching the description, screenshots or anything else.
Also adds keyword-only Spanish (Mexico) and French (Canada) localizations: the US
storefront also reads es-MX keywords and Canada reads fr-CA, so each adds 100
characters of search terms. Their name, subtitle and description are the English
ones, so players there see the same page. See store/ios_listing.md.

  ~/.appstoreconnect/venv/bin/python tools/asc_aso.py <app-id>        # 6819941762
  ~/.appstoreconnect/venv/bin/python tools/asc_aso.py <app-id> --check   # print only

Needs a version in "Prepare for Submission" (create the next version first). The
subtitle and keywords go to review with that version.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import asc  # noqa: E402

B = "https://api.appstoreconnect.apple.com/v1"

SUBTITLE = "Cozy Cute Animal Rescue Game"   # <= 30
# No word that is already in the name (egg, escape, block, puzzle, match) or the
# subtitle (cozy, cute, animal, rescue, game): Apple combines them for free.
KEYWORDS = {
    "en-US": "pet,kawaii,kitty,puppy,relax,chill,brain,teaser,logic,casual,3d,rotate,daily,collect,offline,boss",
    "es-MX": "cat,dog,bunny,kitten,hamster,penguin,sphere,spin,critters,blast,tile,stack,zen,calm,satisfying,iq",
    "fr-CA": "cat,dog,bunny,kitten,hamster,penguin,sphere,spin,critters,blast,tile,stack,zen,calm,satisfying,iq",
}
EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}


def _state(attrs: dict) -> str:
    return attrs.get("state") or attrs.get("appStoreState") or ""


def main(app_id: str, check: bool) -> None:
    assert len(SUBTITLE) <= 30, SUBTITLE
    for loc, kw in KEYWORDS.items():
        assert len(kw) <= 100, (loc, len(kw))
        print(f"{loc} keywords: {len(kw)}/100")
    print(f"subtitle: {SUBTITLE!r} ({len(SUBTITLE)}/30)")

    vers = asc.call("GET", f"{B}/apps/{app_id}/appStoreVersions?filter[platform]=IOS&limit=10")["data"]
    ver = next((v for v in vers if _state(v["attributes"]) in EDITABLE), None)
    if ver is None:
        sys.exit("no iOS version in Prepare for Submission: create the next version in App Store Connect first")
    infos = asc.call("GET", f"{B}/apps/{app_id}/appInfos")["data"]
    info = next((i for i in infos if _state(i["attributes"]) in EDITABLE), None)
    if info is None:
        sys.exit("no editable app info (it opens with a new version)")
    print("version", ver["attributes"]["versionString"])
    if check:
        return

    vlocs = {l["attributes"]["locale"]: l for l in
             asc.call("GET", f"{B}/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]}
    ilocs = {l["attributes"]["locale"]: l for l in
             asc.call("GET", f"{B}/appInfos/{info['id']}/appInfoLocalizations")["data"]}
    en_v = vlocs["en-US"]["attributes"]
    en_i = ilocs["en-US"]["attributes"]

    for loc, kw in KEYWORDS.items():
        # App info (name, subtitle): the subtitle everywhere, the English name.
        if loc in ilocs:
            asc.call("PATCH", f"{B}/appInfoLocalizations/{ilocs[loc]['id']}", json={"data": {
                "type": "appInfoLocalizations", "id": ilocs[loc]["id"], "attributes": {"subtitle": SUBTITLE}}})
        else:
            asc.call("POST", f"{B}/appInfoLocalizations", json={"data": {
                "type": "appInfoLocalizations",
                "attributes": {"locale": loc, "name": en_i["name"], "subtitle": SUBTITLE,
                               "privacyPolicyUrl": en_i.get("privacyPolicyUrl")},
                "relationships": {"appInfo": {"data": {"type": "appInfos", "id": info["id"]}}}}})
        # Version text: keywords; a new locale copies the English description.
        # Creating the app-info locale also creates an empty version locale, so
        # look again and fill whatever English text it lacks.
        vlocs = {l["attributes"]["locale"]: l for l in
                 asc.call("GET", f"{B}/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]}
        if loc in vlocs:
            attrs = {"keywords": kw}
            for k in ("description", "promotionalText", "supportUrl", "marketingUrl", "whatsNew"):
                if en_v.get(k) and not vlocs[loc]["attributes"].get(k):
                    attrs[k] = en_v[k]
            asc.call("PATCH", f"{B}/appStoreVersionLocalizations/{vlocs[loc]['id']}", json={"data": {
                "type": "appStoreVersionLocalizations", "id": vlocs[loc]["id"], "attributes": attrs}})
        else:
            attrs = {"locale": loc, "keywords": kw}
            for k in ("description", "promotionalText", "supportUrl", "marketingUrl", "whatsNew"):
                if en_v.get(k):
                    attrs[k] = en_v[k]
            asc.call("POST", f"{B}/appStoreVersionLocalizations", json={"data": {
                "type": "appStoreVersionLocalizations", "attributes": attrs,
                "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": ver["id"]}}}}})
        print(loc, "subtitle + keywords" + ("" if loc in vlocs else " (new locale, English text)"))
    print("New locales need screenshots: App Store Connect uses the English ones when a locale has none.")


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    main(sys.argv[1], "--check" in sys.argv)

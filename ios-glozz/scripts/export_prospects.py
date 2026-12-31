"""Export the Glozz prospect spreadsheet (Glozz_pros_a_contacter_complet.xlsx) to bundled JSON.

Usage: python3 export_prospects.py <path/to/xlsx> <output.json>
"""
import json
import sys

import openpyxl


def clean(v):
    if v is None:
        return None
    s = str(v).strip()
    return s or None


def main(src: str, dst: str) -> None:
    wb = openpyxl.load_workbook(src, data_only=True, read_only=True)
    out = []
    ws = wb["Contacts"]
    for i, row in enumerate(ws.iter_rows(values_only=True)):
        if i == 0 or row[1] is None:
            continue
        out.append({
            "n": int(row[0]) if row[0] else i,
            "name": clean(row[1]),
            "city": clean(row[2]),
            "dept": clean(row[3]),
            "phone": clean(row[4]),
            "email": clean(row[5]),
            "instagram": clean(row[11]),
            "activity": clean(row[12]),
            "services": clean(row[13]),
            "region": clean(row[15]),
            "priority": int(row[16]) if isinstance(row[16], (int, float)) else 3,
            "website": clean(row[17]),
            "info": clean(row[20]),
            "kind": "pro",
        })
    ws = wb["Réseaux et partenaires"]
    for i, row in enumerate(ws.iter_rows(values_only=True)):
        if i == 0 or row[1] is None:
            continue
        out.append({
            "n": 100000 + int(row[0]),
            "name": clean(row[1]),
            "city": None,
            "dept": None,
            "phone": clean(row[4]),
            "email": clean(row[5]),
            "instagram": None,
            "activity": clean(row[2]),
            "services": clean(row[3]),
            "region": None,
            "priority": 0,
            "website": clean(row[12]),
            "info": clean(row[11]),
            "kind": "reseau",
        })
    with open(dst, "w", encoding="utf-8") as f:
        json.dump([{k: v for k, v in o.items() if v is not None} for o in out], f, ensure_ascii=False, separators=(",", ":"))
    print(len(out), "contacts")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])

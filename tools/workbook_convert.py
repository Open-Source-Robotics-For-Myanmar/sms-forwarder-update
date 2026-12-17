#!/usr/bin/env python3
"""Convert the specified workbook to a private, source-audited import file."""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
from openpyxl import load_workbook

SHEET = 'Opertor Sorting 23-27'

def convert(path, identity):
    wb = load_workbook(path, read_only=True, data_only=False)
    try:
        sheet = wb[SHEET]
        headers = [sheet.cell(2, col).value for col in range(6, 15)]
        records = []
        for cells in sheet.iter_rows(min_row=3, max_row=429, min_col=1, max_col=max(20, sheet.max_column)):
            first = cells[0].value
            if isinstance(first, bool) or not isinstance(first, (int, float)):
                continue
            raw = []
            for index, cell in enumerate(cells, 1):
                value = cell.value
                if isinstance(value, (datetime.datetime, datetime.date, datetime.time, datetime.timedelta)):
                    value = value.isoformat() if hasattr(value, 'isoformat') else str(value)
                raw.append({'column': index, 'type': cell.data_type, 'value': value, 'number_format': cell.number_format if getattr(cell, 'has_style', False) else None})
            classes = [str(headers[i]) for i, cell in enumerate(cells[5:14]) if headers[i] is not None and cell.value not in (None, '')]
            def string(index):
                v = cells[index].value
                return '' if v is None else str(v)
            records.append({'row': cells[0].row, 'name': string(1), 'email': string(19), 'operator': string(18), 'classes': classes, 'raw': raw})
        return {'format': 1, 'workbook': identity, 'sheet': SHEET, 'records': records}
    finally:
        wb.close()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('workbook', type=Path)
    p.add_argument('output', type=Path, help='new private output file; never an app asset')
    p.add_argument('--identity', default='rom-robotic-student-data-operator-sorting-23-27', help='stable workbook identity; keep same for repeated imports')
    args = p.parse_args()
    doc = convert(args.workbook, args.identity)
    encoded = json.dumps(doc, ensure_ascii=False, separators=(',', ':'), allow_nan=False).encode('utf-8')
    fd = os.open(args.output, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
    try:
        with os.fdopen(fd, 'wb') as f:
            f.write(encoded)
    except BaseException:
        args.output.unlink(missing_ok=True)
        raise
    print('records:', len(doc['records']), 'sha256:', hashlib.sha256(encoded).hexdigest())

if __name__ == '__main__': main()

import importlib.util
import tempfile
import unittest
from pathlib import Path
from openpyxl import Workbook

spec = importlib.util.spec_from_file_location('convert', Path(__file__).resolve().parents[1] / 'tools' / 'workbook_convert.py')
converter = importlib.util.module_from_spec(spec)
spec.loader.exec_module(converter)

class ConvertTest(unittest.TestCase):
    def test_rows_and_raw_types_and_operator_not_phone(self):
        wb = Workbook()
        sheet = wb.active
        sheet.title = 'Opertor Sorting 23-27'
        sheet['F2'], sheet['G2'] = 'First', 'Second'
        sheet['A3'], sheet['B3'], sheet['F3'], sheet['R3'], sheet['S3'] = 1, 'Synthetic', 'x', 91234567, 'Foreign'
        sheet['A4'], sheet['G4'], sheet['R4'] = 2, 'x', '00123'
        sheet['A5'], sheet['B5'] = '=COUNT(A3:A4)', 'ignore'
        with tempfile.TemporaryDirectory() as d:
            path = Path(d)/'input.xlsx'
            wb.save(path)
            out = converter.convert(path, 'identity')
        self.assertEqual(len(out['records']), 2)
        a, b = out['records']
        self.assertEqual(a['classes'], ['First'])
        self.assertEqual(a['operator'], 'Foreign')
        self.assertEqual(a['raw'][17]['value'], 91234567)
        self.assertEqual(b['raw'][17]['value'], '00123')
        self.assertEqual(b['name'], '')
        self.assertNotIn('phone', a)

if __name__ == '__main__': unittest.main()

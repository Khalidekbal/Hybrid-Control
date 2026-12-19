"""Read the tables of Controller_Specs_Results.xlsx (standard library + lxml only)."""
import re, zipfile
from lxml import etree
N = {'m': 'http://schemas.openxmlformats.org/spreadsheetml/2006/main'}
RID = '{http://schemas.openxmlformats.org/officeDocument/2006/relationships}id'

def read(path):
    """-> {sheet name: [[cell text, ...], ...]}"""
    z = zipfile.ZipFile(path); x = lambda n: etree.fromstring(z.read(n))
    ss = [''.join(s.itertext()) for s in x('xl/sharedStrings.xml').findall('m:si', N)] if 'xl/sharedStrings.xml' in z.namelist() else []
    rel = {r.get('Id'): r.get('Target') for r in x('xl/_rels/workbook.xml.rels')}; out = {}
    for s in x('xl/workbook.xml').iter('{%s}sheet' % N['m']):
        rows = []
        for r in x('xl/' + rel[s.get(RID)].replace('/xl/', '')).iter('{%s}row' % N['m']):
            row = {}
            for c in r.findall('m:c', N):
                k = 0
                for ch in re.match('[A-Z]+', c.get('r')).group(): k = k * 26 + ord(ch) - 64
                v = c.find('m:v', N); t = c.get('t')
                row[k] = ss[int(v.text)] if t == 's' and v is not None else ''.join(c.find('m:is', N).itertext()) if t == 'inlineStr' else (v.text if v is not None else '')
            rows.append([row.get(i, '') for i in range(1, max(row, default=0) + 1)])
        out[s.get('name')] = rows
    return out

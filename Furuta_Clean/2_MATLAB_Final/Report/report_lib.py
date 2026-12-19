"""Small Word builder for the final report: A4, the Team 6 style (header, footer, colours, captions)."""
import io, re, os
from docx import Document
from docx.enum.section import WD_SECTION
from docx.enum.table import WD_TABLE_ALIGNMENT, WD_CELL_VERTICAL_ALIGNMENT as VA
from docx.enum.text import WD_ALIGN_PARAGRAPH as AL, WD_BREAK
from docx.oxml import OxmlElement as E, parse_xml
from docx.oxml.ns import qn, nsdecls
from docx.shared import Pt, Cm, Emu, RGBColor
from PIL import Image

BLUE, INK, GREY = '155E91', '162733', '365669'
W = 16.3                                    # text width, cm

def el(tag, **a):
    e = E(tag)
    for k, v in a.items(): e.set(qn('w:' + k), str(v))
    return e

def pic(f):
    """File name, or a clean copy in memory for JPEG files without a standard header."""
    if not f.lower().endswith(('.jpg', '.jpeg')): return f
    b = io.BytesIO(); Image.open(f).convert('RGB').save(b, 'JPEG', quality=90, dpi=(96, 96)); b.seek(0); return b

class Report:
    def __init__(s, root):
        s.root, s.items, s.n = root, [], {}
        s.d = Document(); s._styles(); s.nf = s.nt = 0; s.first = True
    # ---- content (collected first, so that {fig:x} and {tab:x} can point forward)
    def add(s, kind, *a, **k): s.items.append((kind, a, k))
    def h1(s, t, page=True): s.add('h', 1, t, page)
    def h2(s, t): s.add('h', 2, t, False)
    def h3(s, t): s.add('h', 3, t, False)
    def p(s, *t):
        for x in t: s.add('p', x)
    def note(s, t): s.add('note', t)
    def eq(s, *t):
        for x in t: s.add('eq', x)
    def code(s, t): s.add('code', t.strip('\n'))
    def bullets(s, *t):
        for x in t: s.add('li', x, 'List Bullet')
    def steps(s, *t):
        for i, x in enumerate(t): s.add('li', x, 'List Number', i == 0)
    def fig(s, key, files, cap, width=W, maxh=20):
        s.nf += 1; s.n['fig:' + key] = s.nf; s.add('fig', [files] if isinstance(files, str) else files, cap, width, maxh, s.nf)
    def tab(s, key, head, rows, cap, widths=None, size=10.5):
        s.nt += 1; s.n['tab:' + key] = s.nt; s.add('tab', head, rows, cap, widths, size, s.nt)
    def ref(s, n, t): s.add('ref', n, t)
    def link(s, url): s.add('link', url)
    # ---- build
    def _styles(s):
        d = s.d; sec = d.sections[0]
        sec.page_width, sec.page_height = Cm(21), Cm(29.7)
        sec.left_margin, sec.right_margin, sec.top_margin, sec.bottom_margin = Cm(2.4), Cm(2.3), Cm(3.2), Cm(2.0)
        sec.header_distance, sec.footer_distance = Cm(0.5), Cm(0.8)
        def st(name, size, color, bold=False, it=False, before=0, after=0, line=1.08, align=None, keep=False):
            x = d.styles[name]; f = x.font; f.name = 'Calibri'; f.size = Pt(size); f.bold = bold; f.italic = it; f.color.rgb = RGBColor.from_string(color)
            rf = x.element.get_or_add_rPr().get_or_add_rFonts()
            for k in list(rf.attrib): del rf.attrib[k]
            for k in ('ascii', 'hAnsi', 'cs', 'eastAsia'): rf.set(qn('w:' + k), 'Calibri')
            pf = x.paragraph_format; pf.space_before, pf.space_after, pf.line_spacing = Pt(before), Pt(after), line; pf.keep_with_next = keep
            if align is not None: pf.alignment = align
        st('Normal', 12, INK, after=7, line=1.12)
        st('Heading 1', 19, BLUE, before=0, after=8, keep=True)
        st('Heading 2', 15, BLUE, bold=True, before=8, after=4, keep=True)
        st('Heading 3', 12.5, BLUE, bold=True, before=6, after=3, keep=True)
        st('Caption', 10, GREY, it=True, before=3, after=9, align=AL.CENTER)
        st('List Bullet', 12, INK, after=3); st('List Number', 12, INK, after=3)
        for n, (b, ind, aft) in {'toc 1': (True, 0, 1), 'toc 2': (False, .6, 0)}.items():
            x = d.styles.add_style(n, 1) if n not in [q.name for q in d.styles] else d.styles[n]
            x.base_style = d.styles['Normal']; x.font.size = Pt(10.5); x.font.bold = b; x.paragraph_format.left_indent = Cm(ind); x.paragraph_format.space_after = Pt(aft); x.paragraph_format.space_before = Pt(2 if b else 0); x.paragraph_format.line_spacing = 1
            x.paragraph_format.tab_stops.add_tab_stop(Cm(W), 2, 1)
        # header
        h = sec.header; p = h.paragraphs[0]; p.paragraph_format.space_after = Pt(10); p.paragraph_format.line_spacing = 1
        p._p.get_or_add_pPr().append(parse_xml('<w:pBdr %s><w:top w:val="single" w:sz="36" w:space="1" w:color="%s"/><w:bottom w:val="single" w:sz="8" w:space="1" w:color="%s"/></w:pBdr>' % (nsdecls('w'), BLUE, BLUE)))
        t = h.add_table(1, 2, Cm(W)); t.autofit = False
        for c, w in zip(t.rows[0].cells, (W - 2.6, 2.6)): c.width = Cm(w)
        c = t.cell(0, 0)
        for i, x in enumerate(('Ain Shams University', 'Faculty of Engineering', 'Mechatronics Engineering Department')):
            q = c.paragraphs[0] if i == 0 else c.add_paragraph(); q.paragraph_format.space_after = Pt(0); q.paragraph_format.line_spacing = 1
            r = q.add_run(x); r.bold = True; r.font.size = Pt(11.5); s._font(r, 'Palatino Linotype'); r.font.color.rgb = RGBColor.from_string('161616')
        q = t.cell(0, 1).paragraphs[0]; q.alignment = AL.RIGHT; q.add_run().add_picture(pic(os.path.join(s.root, 'assets', 'asu_logo.jpg')), height=Cm(1.55))
        q = h.add_paragraph(); q.paragraph_format.space_after = Pt(0); q.paragraph_format.line_spacing = Pt(9)
        # footer
        p = sec.footer.paragraphs[0]; p.paragraph_format.tab_stops.add_tab_stop(Cm(7.3)); p.paragraph_format.tab_stops.add_tab_stop(Cm(W), 2)
        p._p.get_or_add_pPr().append(parse_xml('<w:pBdr %s><w:top w:val="single" w:sz="6" w:space="5" w:color="%s"/></w:pBdr>' % (nsdecls('w'), BLUE)))
        r = p.add_run('TEAM 6     /     FURUTA PENDULUM\tFALL 2026\t'); r.bold = True; r.font.size = Pt(9); r.font.color.rgb = RGBColor.from_string(BLUE)
        s._field(p, 'PAGE')
    def _font(s, r, name):
        rf = r._r.get_or_add_rPr().get_or_add_rFonts()
        for k in ('ascii', 'hAnsi', 'cs', 'eastAsia'): rf.set(qn('w:' + k), name)
    def _field(s, p, code, text='1'):
        for kind in ('begin', 'instr', 'separate', 'text', 'end'):
            r = p.add_run()
            if kind == 'instr': x = el('w:instrText'); x.text = ' %s ' % code; x.set('{http://www.w3.org/XML/1998/namespace}space', 'preserve'); r._r.append(x)
            elif kind == 'text': r.text = text
            else: r._r.append(el('w:fldChar', fldCharType=kind))
    def runs(s, p, t, size=None, bold=None, color=None):
        t = re.sub(r'\{((?:fig|tab):[\w-]+)\}', lambda m: ('Figure ' if m[1][0] == 'f' else 'Table ') + str(s.n[m[1]]), t)
        for part in re.split(r'(\*\*.+?\*\*|`.+?`)', t):
            if not part: continue
            b, c = part.startswith('**'), part.startswith('`'); txt = part.strip('*') if b else part.strip('`') if c else part
            bits = [txt] if c else re.split(r'(?<![A-Za-z0-9_])([A-Za-z])_([a-zA-Z])(?![A-Za-z0-9_])', txt)
            for j in range(1, len(bits), 3): s._run(p, bits[j-1] + bits[j], b, c, size, bold, color); s._run(p, bits[j+1], b, c, size, bold, color).font.subscript = True
            s._run(p, bits[-1], b, c, size, bold, color)
        return p
    def _run(s, p, txt, b, c, size, bold, color):
            r = p.add_run(txt)
            if b or bold: r.bold = True
            if c: s._font(r, 'Consolas'); r.font.size = Pt((size or 12) - 1.5)
            elif size: r.font.size = Pt(size)
            if color: r.font.color.rgb = RGBColor.from_string(color)
            return r
    def cover(s, names, photo):
        d = s.d
        def line(t, size, color, after, f='Palatino Linotype'):
            p = d.add_paragraph(); p.alignment = AL.CENTER; p.paragraph_format.space_after = Pt(after); r = p.add_run(t); r.bold = True; r.font.size = Pt(size); r.font.color.rgb = RGBColor.from_string(color); s._font(r, f)
        line('MCT411   ·   MCT413s   ·   MCT414', 16, '1F6FA8', 4); line('Fall 2026', 13, BLUE, 12)
        line('Furuta Pendulum', 24, '161616', 4); line('Final Report, Team 6', 17, '161616', 10)
        p = d.add_paragraph(); p.alignment = AL.CENTER; p.add_run().add_picture(pic(os.path.join(s.root, 'figures', photo)), height=Cm(8.2))
        s._table(['Name', 'ID'], names, [11, 5.3], 12, font='Palatino Linotype', center=True, boldfirst=False)
        line('', 6, INK, 2); line('Hybrid swing-up and upright balance on an ESP32', 13, BLUE, 0)
    def toc(s):
        p = s.d.add_paragraph(); p.paragraph_format.page_break_before = True; r = p.add_run('Table of Contents'); r.font.size = Pt(19); r.font.color.rgb = RGBColor.from_string(BLUE)
        s._field(s.d.add_paragraph(), 'TOC \\o "1-2" \\h \\z \\u', 'contents')
    def _table(s, head, rows, widths, size, font=None, center=False, boldfirst=True):
        n = len(head); widths = widths or [1]*n; k = W/sum(widths); t = s.d.add_table(0, n); t.alignment = WD_TABLE_ALIGNMENT.CENTER; t.autofit = False
        pr = t._tbl.tblPr
        pr.append(parse_xml('<w:tblCellMar %s><w:top w:w="45" w:type="dxa"/><w:left w:w="90" w:type="dxa"/><w:bottom w:w="45" w:type="dxa"/><w:right w:w="90" w:type="dxa"/></w:tblCellMar>' % nsdecls('w')))
        for g, w in zip(t._tbl.tblGrid.findall(qn('w:gridCol')), widths): g.set(qn('w:w'), str(int(w*k*567)))
        for i, row in enumerate([head] + rows):
            tr = t.add_row(); trp = tr._tr.get_or_add_trPr(); trp.append(el('w:cantSplit'))
            if i == 0: trp.append(el('w:tblHeader'))
            assert len(row) == n, row
            for j, (c, x) in enumerate(zip(tr.cells, row)):
                c.width = Cm(widths[j]*k); c.vertical_alignment = VA.CENTER
                c._tc.get_or_add_tcPr().append(parse_xml('<w:shd %s w:val="clear" w:color="auto" w:fill="%s"/>' % (nsdecls('w'), BLUE if i == 0 else 'EAF3F9' if i % 2 else 'F8FBFD')))
                p = c.paragraphs[0]; p.paragraph_format.space_after = Pt(0); p.paragraph_format.line_spacing = 1; p.alignment = AL.CENTER if center else AL.LEFT
                p.paragraph_format.keep_with_next = i < len(rows) or not center
                s.runs(p, str(x), size, i == 0 or (j == 0 and boldfirst), 'FFFFFF' if i == 0 else INK)
                if font:
                    for r in p.runs: s._font(r, font)
        return t
    def build(s):
        d = s.d
        for kind, a, k in s.items:
            if kind == 'h':
                p = d.add_paragraph(style='Heading %d' % a[0]); s.runs(p, a[1]); p.paragraph_format.page_break_before = a[2]
            elif kind == 'p': p = d.add_paragraph(); p.alignment = AL.JUSTIFY; s.runs(p, a[0])
            elif kind == 'li':
                p = d.add_paragraph(style=a[1]); s.runs(p, a[0])
                if a[1] == 'List Number':
                    if a[2]:
                        nb = d.part.numbering_part.element; base = d.styles['List Number'].element.pPr.numPr.numId.val
                        absid = next(n for n in nb.num_lst if n.numId == base).abstractNumId.val
                        num = nb.add_num(absid); num.add_lvlOverride(0).add_startOverride(1); s.num = num.numId
                    np_ = p._p.get_or_add_pPr().get_or_add_numPr(); np_.get_or_add_ilvl().val = 0; np_.get_or_add_numId().val = s.num
            elif kind == 'link':
                p = d.add_paragraph(); x = el('w:hyperlink'); x.set(qn('r:id'), d.part.relate_to(a[0], 'http://schemas.openxmlformats.org/officeDocument/2006/relationships/hyperlink', is_external=True))
                q = s._run(p, a[0], True, False, None, None, BLUE); q.font.underline = True; x.append(q._r); p._p.append(x)
            elif kind == 'note': p = d.add_paragraph(); p.paragraph_format.space_after = Pt(8); s.runs(p, a[0], 10, color=GREY)
            elif kind == 'ref': p = d.add_paragraph(); pf = p.paragraph_format; pf.left_indent, pf.first_line_indent, pf.space_after = Cm(1), Cm(-1), Pt(4); pf.tab_stops.add_tab_stop(Cm(1)); s.runs(p, '[%s]\t%s' % a, 11)
            elif kind == 'eq':
                p = d.add_paragraph(); p.alignment = AL.CENTER; p.paragraph_format.space_after = Pt(6)
                t = a[0].replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
                p._p.append(parse_xml('<m:oMathPara xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math" %s><m:oMath><m:r><w:rPr><w:rFonts w:ascii="Cambria Math" w:hAnsi="Cambria Math"/><w:sz w:val="%d"/></w:rPr><m:t xml:space="preserve">%s</m:t></m:r></m:oMath></m:oMathPara>' % (nsdecls('w'), 23, t)))
            elif kind == 'code':
                L = a[0].split('\n')
                for i, x in enumerate(L):
                    p = d.add_paragraph(); pf = p.paragraph_format; pf.space_after, pf.line_spacing = Pt(8 if i == len(L)-1 else 0), 1; pf.keep_together = True; pf.keep_with_next = i < min(3, len(L)-1)
                    p._p.get_or_add_pPr().append(parse_xml('<w:shd %s w:val="clear" w:color="auto" w:fill="EDF4F9"/>' % nsdecls('w')))
                    r = p.add_run(x or ' '); r.font.size = Pt(9); s._font(r, 'Consolas')
            elif kind == 'fig':
                files, cap, w, mh, n = a; p = d.add_paragraph(); p.alignment = AL.CENTER; p.paragraph_format.keep_with_next = True; p.paragraph_format.space_after = Pt(2); p.paragraph_format.line_spacing = 1
                each = (w - .25*(len(files)-1))/len(files)
                for i, x in enumerate(files):
                    f = x if os.path.isabs(x) else os.path.join(s.root, 'figures', x); iw, ih = Image.open(f).size; cw = min(each, mh*iw/ih)
                    if i: p.add_run(' ')
                    p.add_run().add_picture(pic(f), width=Cm(cw))
                    p.runs[-1]._r.xpath('.//wp:docPr')[0].set('descr', re.sub(r'[*`]', '', cap)[:240])
                s.runs(d.add_paragraph(style='Caption'), 'Figure %d.  %s' % (n, cap), 10)
            elif kind == 'tab':
                head, rows, cap, wid, size, n = a; s._table(head, rows, wid, size)
                s.runs(d.add_paragraph(style='Caption'), 'Table %d.  %s' % (n, cap), 10)

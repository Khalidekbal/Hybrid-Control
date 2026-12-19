"""Only Sections 25, 26 and Appendices A, B of the final report, with the figure and table numbers of the team's Word copy.
python build_section_25_26.py out.docx   (then word_finalize.ps1, as in build_final_report.cmd)"""
import copy, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); __file__ = os.path.join(HERE, 'build_final_report.py')
src = open(__file__, encoding='utf-8').read()
part = lambda a, z: src[src.index(a):src.index(z)]
exec(src[:src.index("h1('1. Introduction')")])
S = {r['run']: r for r in D('metrics_sim_vs_rig.csv')}
R.nf, R.nt = 35, 24; exec(part("h1('25. Sim", "h1('27. Disc"))
R.nt = 35; exec(part("h1('Appendix A.", "h1('Appendix C."))
R.build(); d = R.d
from docx.oxml.ns import qn
from docx.oxml import OxmlElement
def start(sec, n):
    for x in sec.findall(qn('w:pgNumType')): sec.remove(x)
    x = OxmlElement('w:pgNumType'); x.set(qn('w:start'), str(n)); sec.find(qn('w:pgMar')).addnext(x)
last = d.element.body.sectPr; first = copy.deepcopy(last); start(first, 37); start(last, 49)      # pages of the team's copy
ap = next(p for p in d.paragraphs if p.text.startswith('Appendix A.')); ap.paragraph_format.page_break_before = False
q = ap.insert_paragraph_before(); q.paragraph_format.space_after = 0; q._p.get_or_add_pPr().append(first)
d.core_properties.title = 'Furuta Pendulum: Sections 25, 26 and Appendices A, B'; d.core_properties.author = 'Team 6'
d.save(sys.argv[1]); print('ok')

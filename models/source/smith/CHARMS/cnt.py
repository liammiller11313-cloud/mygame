import sys; sys.path.insert(0,'.'); import smith, charms, shape as sh, studio_bl as st; st.reset(2); smith.shapes('.', 'CHARMS1', charms); sh.cull(); sh.count(); smith.pack()

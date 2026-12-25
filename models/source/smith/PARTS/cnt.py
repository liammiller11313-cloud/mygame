import sys; sys.path.insert(0,'.'); import smith, parts, shape as sh, studio_bl as st; st.reset(2); smith.shapes('.', 'PARTS1', parts); sh.cull(); sh.count(); smith.pack()

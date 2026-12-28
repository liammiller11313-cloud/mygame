"""off.py <tree> <out> : a copy of the tree with every new part of alpha 80a switched off"""
import sys,os,shutil,re
S,O=map(os.path.abspath,sys.argv[1:3])
if os.path.exists(O): sys.exit(O+' is there already')
shutil.copytree(S,O,symlinks=True)
C=O+'/src/shared/Config/'
def sub(f,pairs):
    s=open(C+f).read()
    for a,b,n in pairs:
        k=len(re.findall(a,s,re.M)); assert k==n,(f,a,k); s=re.sub(a,b,s,flags=re.M)
    open(C+f,'w').write(s)
for f in 'Classic Season Sheet Feedback Hardness Inventory Look Badge PlayerList'.split():
    sub(f+'Config.lua',[(r'^(%sConfig\.Enabled = )true'%f,r'\1false',1)])
sub('GameModeConfig.lua',[(r'^local ALONE_FAIR = true','local ALONE_FAIR = false',1),(r'^\tOwnLine = true','\tOwnLine = false',1)])
sub('GameConfig.lua',[(r'^\tSpawnApart = 3\.5','\tSpawnApart = 0',1),(r'^\tWallsClient = true','\tWallsClient = false',1),(r'^\tWallsServer = true','\tWallsServer = false',1),(r'^\tSayWhy = true','\tSayWhy = false',1)])
sub('WallyConfig.lua',[(r'^(\tAlone = table\.freeze\(\{\n\t\tEnabled = )true',r'\1false',1)])
sub('TourConfig.lua',[(r'^TourConfig\.PlayNow = true','TourConfig.PlayNow = false',1)])
sub('EconomyConfig.lua',[(r'^EconomyConfig\.FirstMatchPay = 750','EconomyConfig.FirstMatchPay = 0',1),(r'^(EconomyConfig\.Newcomers = \{\n\tEnabled = )true',r'\1false',1)])
sub('ProgressionConfig.lua',[(r'^ProgressionConfig\.FirstMatchEnabled = true','ProgressionConfig.FirstMatchEnabled = false',1)])
sub('UITheme.lua',[(r'^\tPressEverywhere = true','\tPressEverywhere = false',1),(r'^\tAskBeforeLeaving = true','\tAskBeforeLeaving = false',1),(r'^\tAskWhenOut = true','\tAskWhenOut = false',1),(r'^\tBest = true','\tBest = false',1),(r'^\tNameKiller = true','\tNameKiller = false',1)])
sub('TipConfig.lua',[(r'^(TipConfig\.Waiting = table\.freeze\(\{ Enabled = )true',r'\1false',1),(r'^(TipConfig\.Waiting = .*HoldOn = )true',r'\1false',1)])
sub('GameModeConfig.lua',[(r'^\tLobbyCountdownDecided = 8','\tLobbyCountdownDecided = 20',1),(r'^\tLobbyCountdownAlone = 5','\tLobbyCountdownAlone = 20',1)])
print('all off:',O)

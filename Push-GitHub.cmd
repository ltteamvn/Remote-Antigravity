@echo off
cd /d "%~dp0"
if not exist .git git init -b main
git remote get-url origin >nul 2>&1 || git remote add origin https://github.com/ltteamvn/Remote-Antigravity.git
git add .github/workflows/ipa.yml .gitignore App Bridge/*.py Bridge/requirements.txt Bridge.cmd KetNoi.cmd Push-GitHub.cmd README.md KET-NOI-ANTIGRAVITY.md AGRemote.spec AGRemote.ico version.txt logo.png project.yml || goto done
git diff --cached --quiet || git -c user.name="Remote Project" -c user.email="remote@localhost" commit -m "Add iOS client, MCP bridge and IPA build"
git push -u origin main && start "" "https://github.com/ltteamvn/Remote-Antigravity/actions"
:done
pause

@echo off
chcp 65001 >nul
setlocal
cd /d "%~dp0"

echo ============================================
echo   拾光记事 iOS 上传到 GitHub
echo ============================================
echo.

where git >nul 2>nul
if errorlevel 1 (
  echo [X] 这台电脑还没装 Git。
  echo     先装 Git for Windows，一路默认下一步：
  echo     https://git-scm.com/download/win
  echo     装完重新双击本文件。
  echo.
  pause
  exit /b 1
)

set "GHUSER="
set /p GHUSER=请输入你的 GitHub 用户名（英文那个，不是邮箱）:
if "%GHUSER%"=="" (
  echo [X] 没输用户名，退出了。
  pause
  exit /b 1
)

set "REPO="
set /p REPO=请输入仓库名（要和网页上建的一样，直接回车用 shiguang-todo）:
if "%REPO%"=="" set "REPO=shiguang-todo"

echo.
echo 目标仓库：https://github.com/%GHUSER%/%REPO%
echo.

if not exist ".git" (
  git init >nul
  if errorlevel 1 goto fail
)

git add -A
git -c user.name="%GHUSER%" -c user.email="%GHUSER%@users.noreply.github.com" commit -m "拾光记事 iOS 工程与云编译" >nul 2>nul
git branch -M main >nul 2>nul
git remote remove origin >nul 2>nul
git remote add origin "https://github.com/%GHUSER%/%REPO%.git"

echo 接下来会弹浏览器窗口，按提示登录 / 点 Authorize 授权即可。
echo 如果没弹浏览器，按窗口里给的 8 位代码，打开 https://github.com/login/device 粘贴。
echo.
git push -u origin main
if errorlevel 1 goto fail

echo.
echo [OK] 上传成功！
echo 打开  https://github.com/%GHUSER%/%REPO%/actions
echo 等几分钟，看到绿色对勾后点进去，页面最下面下载 ShiguangTodo-ipa。
echo.
pause
exit /b 0

:fail
echo.
echo [X] 出错了。把上面最后几行英文截图发给助手。
echo     常见原因：仓库还没在网页上建好；用户名或仓库名打错了。
echo.
pause
exit /b 1

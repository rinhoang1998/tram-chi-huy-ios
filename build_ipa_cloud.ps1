param(
    [string]$RepoUrl = "",
    [switch]$NoOpen
)

$ErrorActionPreference = "Stop"
$IosDir = $PSScriptRoot
Set-Location -LiteralPath $IosDir

Write-Host "=== Tram Chi Huy Du An - Cloud iOS .IPA Builder ===" -ForegroundColor Cyan
Write-Host "Thu muc build co lap: $IosDir"

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    throw "Chua co Git trong PATH. Hay cai Git for Windows truoc."
}

# Dam bao CHI khoi tao .git ben trong project-hub\ios-app (tuyet doi khong day code workspace cha)
$LocalGit = Join-Path $IosDir ".git"
if (-not (Test-Path $LocalGit)) {
    Write-Host "Khoi tao git rieng trong project-hub\ios-app..."
    git init -b main
}

# Bao dam nhanh main
git checkout -B main | Out-Null

# Cau hinh user git cuc bo neu may chua co global config
$CurName = git config user.name 2>$null
if (-not $CurName) { git config user.name "TramChiHuy Builder" }
$CurEmail = git config user.email 2>$null
if (-not $CurEmail) { git config user.email "builder@local.projecthub" }

# Stage toan bo source SwiftUI sach (theo .gitignore)
$ProjYml = Get-Content (Join-Path $IosDir "project.yml") -Raw
if ($ProjYml -match 'MARKETING_VERSION:\s*"([^"]+)"') { $Ver = $Matches[1] } else { $Ver = "3.6.3" }
git add -A
$Staged = git status --porcelain
if ($Staged) {
    git commit -m "chore: update TramChiHuyDuAn iOS SwiftUI app (v$Ver)"
} else {
    Write-Host "Khong co thay doi moi can commit."
}

if (-not $RepoUrl) {
    $ExistingOrigin = git remote get-url origin 2>$null
    if ($ExistingOrigin) {
        $RepoUrl = $ExistingOrigin.Trim()
    } else {
        Write-Host ""
        Write-Host "Ban chua truyen -RepoUrl. Hay tao 1 repo GitHub TRONG (khong tick README/License)," -ForegroundColor Yellow
        Write-Host "roi dan link HTTPS cua repo vao day, vi du: https://github.com/ten-ban/tram-chi-huy-ios.git" -ForegroundColor Yellow
        $RepoUrl = (Read-Host "Nhap GitHub Repo URL").Trim()
    }
}

if (-not $RepoUrl) {
    throw "Chua co GitHub Repo URL. Dung lai."
}

$HasOrigin = git remote | Where-Object { $_ -eq "origin" }
if ($HasOrigin) {
    git remote set-url origin $RepoUrl
} else {
    git remote add origin $RepoUrl
}

Write-Host "Dang day ma nguon iOS sach len: $RepoUrl ..." -ForegroundColor Green
git push -u origin main

if ($RepoUrl -match '^https://github\.com/([^/]+)/([^/.]+)(?:\.git)?/?$') {
    $Owner = $Matches[1]
    $Repo = $Matches[2]
    $ActionsUrl = "https://github.com/$Owner/$Repo/actions"
    $ReleaseUrl = "https://github.com/$Owner/$Repo/releases/tag/ios-latest"
    Write-Host ""
    Write-Host "DA DAY XONG! GitHub Actions macos-latest dang bien dich file .ipa (~2 phut)." -ForegroundColor Green
    Write-Host "  - Theo doi tien do build: $ActionsUrl"
    Write-Host "  - Tai truc tiep .ipa khi xong: $ReleaseUrl"
    if (-not $NoOpen) { Start-Process $ActionsUrl }
} else {
    Write-Host "Da push len $RepoUrl. Hay mo tab Actions cua repo tren GitHub de tai file .ipa." -ForegroundColor Green
}

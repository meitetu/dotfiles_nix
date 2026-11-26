{ lib, stdenv, fetchurl, buildNpmPackage, nodejs, makeWrapper, ... }:

# Command Code (https://commandcode.ai) — オープンモデル向けの AI コーディングエージェント。
#
# npm でのみ配布されており nixpkgs には無い。
#
# 注意: 上流の package.json は devDependencies に npm へ publish されて
# いないパッケージ (@byokkit/cmd-provider-anthropic@0.1.5 など) を要求して
# おり、そのままでは npm install が ETARGET で失敗する。
# 実行時には不要なので postPatch で devDependencies と scripts を落とし、
# あわせて package-lock.json を同梱する (lock は生成済みのものを
# pkgs/command-code/package-lock.json に置いている)。
#
# アップデート手順:
#   1. https://www.npmjs.com/package/command-code で最新版を確認
#   2. version と hash を更新:
#      nix-prefetch-url --type sha256 \
#        https://registry.npmjs.org/command-code/-/command-code-<version>.tgz
#      nix hash convert --hash-algo sha256 --to sri <上で出た hash>
#   3. lock を再生成 (npm は nix shell nixpkgs#nodejs で):
#      curl -sL <tarball> | tar xz
#      python -c "import json;d=json.load(open('package/package.json'));d.pop('devDependencies',None);d.pop('scripts',None);json.dump(d,open('/tmp/pkg/package.json','w'),indent=2)"
#      (cd /tmp/pkg && npm install --package-lock-only --ignore-scripts)
#      cp /tmp/pkg/package-lock.json pkgs/command-code/package-lock.json
#   4. npmDepsHash をエラーメッセージの "got:" の値に更新
buildNpmPackage (finalAttrs: {
  pname = "command-code";
  version = "1.93.4";

  src = fetchurl {
    url = "https://registry.npmjs.org/command-code/-/command-code-${finalAttrs.version}.tgz";
    hash = "sha256-E+tjMCm6HFNZxp7AXeu14aYEugwGWtQE84RzVIDFatY=";
  };

  # pkgs/command-code/package-lock.json (devDependencies を除いたもの)
  npmDepsHash = "sha256-2khb9IkDSmqf30uKlXBA/KL0Iyuhv3XMTpGmF9gaa4A=";

  postPatch = ''
    # 実行時に不要な devDependencies / scripts を落とす。
    # 上流の devDependencies には npm に存在しないバージョンが混ざっており、
    # そのままだと npm install が ETARGET で失敗する。
    ${lib.getExe nodejs} -e "
      const fs = require('fs');
      const p = JSON.parse(fs.readFileSync('package.json', 'utf8'));
      delete p.devDependencies;
      delete p.scripts;
      fs.writeFileSync('package.json', JSON.stringify(p, null, 2));
    "
    cp ${./package-lock.json} package-lock.json
  '';

  # dist/ は tsup でビルド済みのものが同梱されているので、
  # npm run build は走らせない。
  dontNpmBuild = true;

  nativeBuildInputs = [ makeWrapper ];

  postInstall = ''
    # bin は 4 つ (cmd / cmdc / command-code / commandcode) あるが、
    # すべて dist/index.mjs を指す。
    for bin in cmd cmdc command-code commandcode; do
      [ -e "$out/bin/$bin" ] || continue
      wrapProgram "$out/bin/$bin" --suffix PATH : ${lib.makeBinPath [ nodejs ]}
    done
  '';

  meta = {
    description = "Coding agent for open models that learns your coding taste";
    homepage = "https://commandcode.ai";
    # UNLICENSED (プロプライエタリ) のため unfree。
    license = lib.licenses.unfree;
    sourceProvenance = [ lib.sourceTypes.fromSource ];
    platforms = lib.platforms.unix;
    mainProgram = "command-code";
  };
})

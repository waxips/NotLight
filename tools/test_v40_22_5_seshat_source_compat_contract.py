from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = (ROOT / "tools/seshat/install_windows.ps1").read_text(encoding="utf-8")
DOCS = (ROOT / "tools/seshat/README.md").read_text(encoding="utf-8")

PINNED = "84c677cf3b916646ea122003236b5ca96039ff2a"
BOOST_SHA256 = "047e927de336af106a24bceba30069980c191529fd76b8dff8eb9a328b48ae1d"
SESHAT_ARCHIVE_SHA256 = "08d0415aa4a9616e736689f566c7e54cecbe2628ab4541bcadebd0ee8e983f4e"


def test_seshat_default_source_is_pinned_instead_of_moving_master() -> None:
    assert f'[string]$Revision = "{PINNED}"' in SCRIPT
    assert "pinned to commit" in DOCS
    assert PINNED in DOCS
    assert SESHAT_ARCHIVE_SHA256 in SCRIPT
    assert "Pinned Seshat source archive SHA-256 mismatch" in SCRIPT


def test_legacy_dependency_profile_is_pinned_and_xerces_is_not_a_notlight_runtime_dependency() -> None:
    assert "https://archives.boost.io/release/1.54.0/source/boost_1_54_0.tar.bz2" in SCRIPT
    assert BOOST_SHA256 in SCRIPT
    assert "boost_1_54_0" in SCRIPT
    assert "-std=gnu++03" in SCRIPT
    assert "BOOST_VERSION != 105400" in SCRIPT
    assert "-Wno-c++11-extensions -Wno-nonnull" in SCRIPT
    assert "mingw-w64-ucrt-x86_64-boost" not in SCRIPT
    assert "mingw-w64-ucrt-x86_64-xerces-c" not in SCRIPT
    assert 'make -j2 FLAGS="$FLAGS" LINK="-lm"' in SCRIPT
    assert "function New-SeshatLegacyCompatibilityInclude" in SCRIPT
    assert "#include <climits>" in SCRIPT
    assert "#include <cfloat>" in SCRIPT


def test_modern_gcc_rnnlib_patch_is_narrow_and_fail_closed() -> None:
    assert "function Convert-SeshatSourceForModernGcc" in SCRIPT
    assert "expected 14 calls" in SCRIPT
    assert "t.template get<$1>()" in SCRIPT
    assert "expected 2 definitions" in SCRIPT
    assert "bool additive = true" in SCRIPT
    assert "bool additive)'" in SCRIPT
    assert "two-phase" in SCRIPT
    assert "Refusing to patch unknown source" in SCRIPT
    assert SCRIPT.index("Convert-SeshatSourceToNotLightScgInkOnly $sourceRoot") < SCRIPT.index(
        "Convert-SeshatSourceForModernGcc $sourceRoot"
    )


def test_scgink_only_source_transform_is_narrow_and_fail_closed() -> None:
    assert "function Convert-SeshatSourceToNotLightScgInkOnly" in SCRIPT
    assert "$xercesIncludes.Count -ne 12" in SCRIPT
    assert "Refusing to patch unknown source" in SCRIPT
    assert "$startMarker = 'void Sample::loadInkML(char *str) {'" in SCRIPT
    assert "$endMarker = 'Sample::~Sample() {'" in SCRIPT
    assert "unexpected method between loadInkML() and the destructor" in SCRIPT
    assert "SCGINK-only Seshat transform left an unexpected Xerces reference" in SCRIPT
    assert "void Sample::loadSCGInk(char *str) {" in SCRIPT
    assert "this NotLight Seshat runtime accepts SCGINK input only" in SCRIPT
    assert "SCGINK-only" in DOCS
    assert "does not depend on Xerces" in DOCS


def test_known_compile_boundaries_are_probed_before_full_make() -> None:
    build = SCRIPT.split("$buildCommand = @'", 1)[1].split("'@", 1)[0]
    preflight = build.index('echo "Running fast Seshat SCGINK-only compatibility preflight..."')
    online_probe = build.index("-fsyntax-only online.cc")
    features_probe = build.index("-fsyntax-only featureson.cc")
    sample_probe = build.index("-fsyntax-only sample.cc")
    weights_probe = build.index("-fsyntax-only rnnlib4seshat/WeightContainer.cpp")
    boost_probe = build.index("-fsyntax-only .notlight_boost_compat_probe.cc")
    full_build = build.index('make -j2 FLAGS="$FLAGS" LINK="-lm"')
    assert preflight < online_probe < features_probe < sample_probe < weights_probe < boost_probe < full_build
    assert "grep -R -n -E 'xercesc::|#include[[:space:]]+<xercesc/'" in build
    assert '#include <boost/version.hpp>' in build
    assert "__cplusplus >= 201103L" in build
    assert '#include "rnnlib4seshat/Helpers.hpp"' in build
    assert "boost::timer timer" in build
    assert "std::vector<int> values(2, 7)" in build
    assert "std::string renderedRange = str(values)" in build
    assert "boost::tuples::tuple<int, int>" in build
    assert "renderedTuple << valuesTuple" in build
    assert "-I$COMPAT_ROOT -I$BOOST_ROOT" in build


def test_runtime_provenance_records_reproducible_scgink_profile() -> None:
    assert 'compatibility_patchset = "notlight-seshat-windows-ucrt64-v4-modern-gcc-scgink-only-pinned-legacy-boost"' in SCRIPT
    assert "unused upstream InkML input adapter and Xerces dependency are removed" in SCRIPT
    assert "boost_headers_version = $boostVersion" in SCRIPT
    assert "boost_headers_archive_sha256 = $boostArchiveSha256" in SCRIPT
    assert "build-only; not shipped in the Seshat runtime" in SCRIPT
    assert "compiler_version = ($compilerVersion" in SCRIPT

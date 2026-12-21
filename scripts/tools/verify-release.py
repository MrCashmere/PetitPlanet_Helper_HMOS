"""用 DevEco 的验签器及标准 ZIP 解析器核对工作区 HAP 与发布 APP。"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
PRODUCT = ROOT / "entry/build/default/outputs/default/entry-default-unsigned.hap"
APP_NAME = "星谷小帮手"
BUNDLE_NAME = "com.cashmere.svt"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def leaf_certificate(data):
    for encoding in ("PEM", "DER"):
        result = subprocess.run(["openssl", "x509", "-inform", encoding, "-outform", "DER"],
                                input=data, capture_output=True)
        if result.returncode == 0:
            return result.stdout
    raise SystemExit("无法解析产品证书")


def verify_signature(hap, signed_product, java, sdk):
    signer = sdk / "default/openharmony/toolchains/lib/hap-sign-tool.jar"
    with tempfile.TemporaryDirectory() as temp:
        result = subprocess.run([str(java), "-jar", str(signer), "verify-app", "-inFile", str(hap),
                                 "-outCertChain", temp + "/chain.cer", "-outProfile", temp + "/profile.p7b"],
                                capture_output=True, text=True)
        if signed_product:
            require(result.returncode == 0, "SDK 签名验证失败")
            config = json.loads((ROOT / "build-profile.json5").read_bytes())["app"]
            product = next(p for p in config["products"] if p["name"] == signed_product)
            material = next(s["material"] for s in config["signingConfigs"] if s["name"] == product["signingConfig"])
            profile = (Path(temp) / "profile.p7b").read_bytes()
            require(profile == (ROOT / material["profile"]).read_bytes(), "包内签名描述与产品配置不符")
            require(leaf_certificate((Path(temp) / "chain.cer").read_bytes()) ==
                    leaf_certificate((ROOT / material["certpath"]).read_bytes()), "包内证书与产品配置不符")
            decoded = subprocess.run(["openssl", "cms", "-verify", "-inform", "DER", "-noverify", "-binary"],
                                     input=profile, capture_output=True, check=True)
            descriptor = json.loads(decoded.stdout)
            kind = "debug" if signed_product == "default" else "release"
            require(descriptor["type"] == kind and descriptor["bundle-info"]["bundle-name"] == BUNDLE_NAME,
                    "签名描述类型或包名错误")
            signature = f"SDK 验签通过，{signed_product} / {kind} Profile"
        else:
            require("No Hap Signing Block before ZIP Central Directory" in result.stdout + result.stderr,
                    "无法确认未签名状态")
            signature = "SDK 验签器确认无签名块"
    return signature


def verify_hap(hap, signed_product, mode, build, expected, java, sdk):
    with zipfile.ZipFile(hap) as archive:
        require(archive.testzip() is None, "ZIP 校验失败")
        info = json.loads(archive.read("pack.info"))["summary"]["app"]
        identity = (info["bundleName"], info["version"]["code"], info["version"]["name"])
        require(identity == expected, "pack.info 版本或标识有误")
        routes = json.loads(archive.read("resources/base/profile/route_map.json"))["routerMap"]
        about = [r for r in routes if r["name"] == "about"]
        require(len(about) == 1 and about[0]["buildFunction"] == "AboutBuilder" and
                about[0]["bundleName"] == BUNDLE_NAME and about[0]["pageSourceFile"] == "src/main/ets/pages/AboutPage.ets",
                "关于页路由未正确入包")
        names = archive.namelist()
        maps = [name for name in names if name.endswith((".map", ".sourcemap"))]
        require(not maps or (mode == "debug" and maps == ["ets/sourceMaps.map"]), f"发现源码映射 {maps}")
        compiled = json.loads(archive.read("module.json"))
        app, module = compiled["app"], compiled["module"]
        require(app["bundleName"] == BUNDLE_NAME and app["vendor"] == build["vendor"], "产物包名或发布者有误")
        require((app["versionCode"], app["versionName"]) == expected[1:], "产物版本有误")
        launcher = next((ability for ability in module["abilities"] if ability["name"] == module["mainElement"]), {})
        require(app["label"] == "$string:app_name" and launcher.get("label") == app["label"]
                and launcher.get("labelId") == app["labelId"], "应用与桌面入口的名称资源有误")
        require(app["buildMode"] == mode and app["debug"] == (mode == "debug"), "产物模式有误")
        permissions = compiled["module"]["requestPermissions"]
        require(sorted(item["name"] for item in permissions) ==
                ["ohos.permission.DETECT_GESTURE", "ohos.permission.VIBRATE"], "产物权限集有误")
        require(archive.read("ets/modules.abc")[:8] == b"PANDA\x00\x00\x00", "Ark 字节码文件有误")
        native = archive.read("libs/arm64-v8a/libentry.so")
        require(native.startswith(b"\x7fELF") and all(method in native for method in
                (b"createDockLens", b"drawDockLens", b"clearDockLens", b"releaseDockLens")), "透镜原生库有误")
        data = [name for name in names if name.startswith("resources/rawfile/")]
        require(set(data) == {"resources/rawfile/data/planet-recipes.json", "resources/rawfile/data/planet-catalog.json"},
                "随包数据文件集有误")
        for name in data:
            require(archive.read(name) == (ROOT / "entry/src/main" / name).read_bytes(), f"数据不一致 {name}")
        items = json.loads(archive.read("resources/rawfile/data/planet-catalog.json"))["items"]
        live = sum(row["scope"] == "公测" for row in items)
        harvests = [row for row in items if row["group"] == "种植" and row["scope"] == "公测"]
        gathering = [row for row in items if row["group"] == "采集" and row["scope"] == "公测"]
        furniture = [row for row in items if row["group"] == "家具" and row["scope"] == "公测"]
        furniture_recipes = [row for row in items if row["group"] == "家具" and row.get("recipe")]
        require(len(items) == 2573 and live == 2350 and len(harvests) == 246 and len(gathering) == 171
                and len(furniture) == 996 and len(furniture_recipes) == 306,
                "随包图鉴不完整")
        for name in ("app_icon.png", "icon_background.png", "icon_foreground.png"):
            resource = "resources/base/media/" + name
            image = archive.read(resource)
            if name == "app_icon.png":
                require(image == (ROOT / "AppScope" / resource).read_bytes(), f"图标不一致 {name}")
            else:
                # 资源编译器将两个图层归一化为 512 像素。
                require(image[:8] == bytes.fromhex("89504e470d0a1a0a")
                        and struct.unpack(">II", image[16:24]) == (512, 512), f"分层图标格式错误 {name}")
        layers = json.loads(archive.read("resources/base/media/layered_image.json"))["layered-image"]
        require(set(layers) == {"background", "foreground"} and len(set(layers.values())) == 2
                and all(value.startswith("$media:") for value in layers.values()), "分层图标引用有误")
    unpacker = sdk / "default/openharmony/toolchains/lib/app_unpacking_tool.jar"
    labels = subprocess.run([str(java), "-cp", str(unpacker), str(Path(__file__).with_name("ReadAppLabels.java")),
                             str(hap), str(app["labelId"])], check=True, capture_output=True, text=True)
    variants = [line.partition("\t") for line in labels.stdout.splitlines()]
    base = [value for config, _, value in variants if config == "base"]
    require(base == [APP_NAME] and all(sep and value == APP_NAME for _, sep, value in variants),
            "编译资源表中的 app_name 有误：" + labels.stdout)
    signature = verify_signature(hap, signed_product, java, sdk)
    print(f"{identity[0]}  {identity[2]} ({identity[1]})  {mode}  arm64-v8a")
    print(f"vendor {app['vendor']}  |  app_name {base[0]}")
    print(f"sourceMaps.map {len(maps)}  |  声明权限 2  |  图鉴 {live} / {len(items)}  |  {signature}")


def verify_app(package, product, mode, build, expected, java, sdk):
    require(product == "ag" and mode == "release", "发布 APP 需指定 ag 签名配置与 release 模式")
    signature = verify_signature(package, product, java, sdk)
    with tempfile.TemporaryDirectory() as temp, zipfile.ZipFile(package) as archive:
        require(archive.testzip() is None, "APP ZIP 校验失败")
        modules = [name for name in archive.namelist() if name.endswith(".hap")]
        require(modules == ["entry-ag-signed.hap"], "APP 模块清单有误")
        info = archive.read("pack.info")
        meta = json.loads(info)["summary"]["app"]
        require((meta["bundleName"], meta["version"]["code"], meta["version"]["name"]) == expected,
                "APP 标识或版本有误")
        module = Path(temp) / modules[0]
        module.write_bytes(archive.read(modules[0]))
        with zipfile.ZipFile(module) as hap:
            require(hap.read("pack.info") == info, "APP 与内嵌 HAP 的包信息不一致")
        # SDK 为标准 APP 签外层，all-signed 还为内嵌 HAP 签名。
        verify_hap(module, product if package.name.endswith("-all-signed.app") else None,
                   mode, build, expected, java, sdk)
    print(f"{package.name} 外层 {signature}")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("hap", nargs="?", type=Path, default=PRODUCT)
    parser.add_argument("--compare", type=Path)
    parser.add_argument("--signed-product", choices=("default", "ag"))
    parser.add_argument("--build-mode", choices=("release", "debug"), default="release")
    args = parser.parse_args()
    hap = args.hap.resolve()
    build = json.loads((ROOT / "AppScope/app.json5").read_text())["app"]
    require(build["bundleName"] == BUNDLE_NAME and build["vendor"] == "cashmere", "工程包名或发布者有误")
    expected = (BUNDLE_NAME, build["versionCode"], build["versionName"])
    studio = Path(os.environ.get("DEVECO_STUDIO_CONTENTS", "/Applications/DevEco-Studio.app/Contents"))
    sdk = Path(os.environ.get("DEVECO_SDK_HOME", studio / "sdk"))
    java = studio / "jbr/Contents/Home/bin/java"
    verify = verify_app if hap.suffix.lower() == ".app" else verify_hap
    verify(hap, args.signed_product, args.build_mode, build, expected, java, sdk)
    digest = hashlib.sha256(hap.read_bytes()).hexdigest()
    print(f"{hap.stat().st_size:,} B  SHA-256 {digest}")
    if args.compare:
        require(hashlib.sha256(args.compare.read_bytes()).hexdigest() == digest, "交付副本与编译产物不一致")
        print("交付副本 SHA-256 一致")


if __name__ == "__main__":
    main()

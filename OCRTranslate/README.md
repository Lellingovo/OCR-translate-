# OCR 翻译 (OCRTranslate)

一个简洁、原生的 macOS 小工具:**截图 → OCR 识别 → AI 翻译**。

- ✅ OCR 完全离线,使用 Apple Vision 框架,识别质量与 macOS 自带「实况文本」一致
- ✅ 翻译走你自己配的 AI 模型 API(任意 **OpenAI 兼容协议** 服务商)
- ✅ API Key 安全存放在 **系统钥匙串(Keychain)**,不写明文配置
- ✅ 支持截图选区、打开本地图片、拖入图片、剪贴板粘贴
- ✅ SwiftUI 原生界面,深色 / 浅色模式自适应

适用环境:**macOS 14 (Sonoma) 及以上**,Apple Silicon 或 Intel。

---

## 一、构建 & 运行

### 方式 A:一键打包成 `.app`(推荐)

在项目目录下执行:

```bash
cd OCRTranslate
./build-app.sh
open .build/arm64-apple-macosx/release/OCRTranslate.app
```

运行后会得到一个标准的 macOS 应用,可以拖到「应用程序」目录长期使用:

```bash
cp -R .build/arm64-apple-macosx/release/OCRTranslate.app /Applications/
```

### 方式 B:用 `swift run` 直接调试

```bash
cd OCRTranslate
swift run
```

> 第一次运行截图功能时,macOS 会请求「屏幕录制」权限,允许后再次操作即可。

### 方式 C:用 Xcode 打开开发

直接打开 `Package.swift`,Xcode 会按 SPM 项目加载,可以 Run / Debug。

---

## 二、配置 AI 模型(后台 API)

首次启动后,按 `⌘,` 打开「设置」→「AI 模型」,填写以下三项:

| 字段 | 说明 |
|------|------|
| **Base URL** | API 根地址,例如 `https://api.deepseek.com/v1` |
| **API Key** | 服务商颁发的密钥,保存在系统钥匙串中 |
| **模型名** | 该服务商支持的具体模型,例如 `deepseek-chat` |

设置里内置了一个「快速填入」下拉菜单,选择常用服务商会自动填好 Base URL 和默认模型:

- DeepSeek
- OpenAI
- 通义千问 DashScope(兼容模式)
- 智谱 GLM
- 月之暗面 Kimi
- 硅基流动 SiliconFlow
- Ollama 本地 (`http://localhost:11434/v1`)

填好后点「测试连接」,如果返回 `OK` 类内容就说明配置无误。

> 任何遵循 OpenAI `/chat/completions` 协议的服务都能直接接入,只需填好对应的 Base URL、Key、模型名即可。Base URL 可以填写到 `/v1` 也可以直接写到 `/chat/completions`,程序会自动补全。

### 自定义提示词

在设置里有「自定义系统提示词」框,留空时使用内置的专业翻译提示词。
你可以填入自己的风格指令,例如:

```
请翻译为口语化中文,保留所有专有名词原文。如果原文是代码,请仅翻译注释。
```

---

## 三、使用

主界面工具栏有三个入口:

| 按钮 | 快捷键 | 说明 |
|------|--------|------|
| 截图识别 | ⌘⇧1 | 拖选屏幕区域,自动识别 |
| 打开图片 | ⌘O | 从文件选取图片 |
| 剪贴板 | ⌘⇧V | 识别剪贴板里的图片 |

也可以直接把图片文件 **拖入左侧面板**。

识别完成后:

- 右上区域显示 **OCR 结果**(可编辑、可复制)
- 右下区域选择「源语言 → 目标语言」,点 **翻译** 或按 ⌘↩ 调用 AI 模型
- 设置中可开启「识别后自动翻译」,粘贴 / 截图后会一气呵成

---

## 四、目录结构

```
OCRTranslate/
├── Package.swift                       SPM 项目清单
├── build-app.sh                        打包成 .app 的脚本
├── README.md
└── Sources/OCRTranslate/
    ├── App.swift                       入口、菜单命令、Settings 场景
    ├── ContentView.swift               主界面 (HSplit + VSplit)
    ├── Settings/
    │   ├── AppSettings.swift           全局配置 (UserDefaults + Keychain)
    │   └── SettingsView.swift          设置窗口 UI (AI / OCR / 关于)
    └── Services/
        ├── OCRService.swift            Vision 文字识别封装
        ├── TranslationService.swift    OpenAI 兼容协议翻译客户端
        ├── ScreenCaptureService.swift  调 /usr/sbin/screencapture 截图
        └── KeychainHelper.swift        极简钥匙串存取
```

---

## 五、常见问题

**Q:截图功能没反应?**
首次使用会触发系统的「屏幕录制」权限弹窗,允许后即可。如果误点了拒绝,可到「系统设置 → 隐私与安全性 → 屏幕录制」中手动添加 `OCRTranslate.app`。

**Q:OCR 识别效果不好?**
打开「设置 → OCR」,把你需要的语言放到最前面,比如以英文为主就设成 `en-US,zh-Hans`。识别语言列表中靠前的会被优先匹配。

**Q:翻译报错 `请先在设置中配置...`?**
检查 Base URL / API Key / 模型名是否都填好;在设置里点「测试连接」可以快速诊断。

**Q:想用本地的 Ollama / vLLM?**
设置预设里有「Ollama 本地」,默认 `http://localhost:11434/v1`,把模型名改成你本地拉好的即可。任何兼容 OpenAI 协议的本地服务都可以这样接入。

**Q:打包好的 .app 拷贝到别的电脑提示「无法打开」?**
脚本里用的是 ad-hoc 签名,只能在编译它的本机或同一开发者环境里直接打开。要分发给别人需要用 Apple 开发者账号做正式签名 + 公证(`codesign` + `notarytool`)。

---

## 六、隐私

- 📷 图片只在本机内存中处理,不写盘、不上传(截图临时文件在 OCR 完成后会被立即清理)
- 🌐 只有「翻译」这一步会把 **OCR 出的纯文本** 发送到你自己配置的 API 服务商
- 🔐 API Key 通过 `Security.framework` 写入系统钥匙串,绑定 `com.ocrtranslate.app` 这个 service

---

## License

MIT

# OCR 小玩具

一个 macOS 菜单栏常驻的小工具:**截图 → OCR 识别 → AI 翻译 → 浮窗显示结果**。

- 全局热键 `⌘1` 一键唤出选区截图
- OCR 完全离线 (Apple Vision 框架,质量与系统「实况文本」一致)
- 翻译通过用户自配的 **OpenAI 兼容协议** AI 模型(DeepSeek / OpenAI / 通义千问 / Kimi / GLM / Ollama 本地 等)
- 自动判断翻译方向:中文 → 英文,其他 → 中文
- API Key 保存在系统钥匙串 (Keychain),源码与仓库中无任何明文密钥

## 子目录

- [`OCRTranslate/`](./OCRTranslate) — 主应用 Swift Package 源码与构建脚本

详见 [`OCRTranslate/README.md`](./OCRTranslate/README.md)。

## 构建

```bash
cd OCRTranslate
./build-app.sh           # 输出 .app
./build-pkg.sh           # 输出 .pkg 到桌面
```

## License

MIT

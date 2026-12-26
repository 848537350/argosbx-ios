# ArgoSBX 部署（iOS 复刻版）

照着视频里那个 App 复刻的 iOS 工具：管理多台 VPS，勾选 Sing-box / Xray 协议，
生成 argosbx 一键命令，App 内直接 SSH 上服务器部署、查看节点、重启、更新内核、卸载。

- 服务器密码/私钥只存在 iPhone 钥匙串，不上传任何地方。
- 部署脚本用的是甬哥官方 argosbx：
  https://github.com/yonggekkk/argosbx

## 没有 Mac，怎么装到 iPhone

整条链路分三步：**云端编译 → 拿到未签名 IPA → 用免费 Apple ID 自签安装**。
全程不需要 Mac，但第一次自签需要一台 Windows 电脑（借用一次也行）。

### 第 1 步：用 GitHub Actions 云端编译（免费）

1. 注册/登录 GitHub，新建一个 **Public** 仓库（公开仓库的 macOS 编译机免费）。
2. 把本项目所有文件上传到仓库根目录。注意 `.github/workflows/build-ios.yml`
   这个隐藏文件夹也要传上去——用 GitHub 网页上传时如果漏了它，
   就在仓库里点 `Add file → Create new file`，文件名填
   `.github/workflows/build-ios.yml`，把本项目里同名文件的内容粘贴进去。
3. 打开仓库的 **Actions** 页，点左侧 `Build iOS IPA (unsigned)` →
   `Run workflow`，等几分钟跑完（绿色对勾）。
4. 点进这次运行记录，底部 **Artifacts** 里下载 `ArgoSBX-ipa`，
   解压得到 `ArgoSBX-unsigned.ipa`。

以后改了代码，重新跑一次 workflow 就能拿到新 IPA。

### 第 2 步：第一次装 SideStore（需要 Windows，只做一次）

SideStore 是装在手机上的自签工具，装好以后续签、装新 IPA 都能在手机上完成，
不用再碰电脑。免费 Apple ID 签名的 App 每 7 天要续签一次，一台设备最多同时装
3 个自签 App（SideStore 自己占 1 个）。

建议专门注册一个 Apple ID 小号用来签名，不要用主力账号。

1. iPhone 上从 App Store 装 **LocalDevVPN**（免费），打开并允许 VPN 配置。
   以后每次在 SideStore 里安装/续签前，先打开它点 Connect。
2. Windows 电脑上装好苹果官网版 iTunes（不要微软商店版），
   再下载 **iLoader**：https://iloader.app
3. 数据线连接 iPhone，解锁并点「信任」，在 iLoader 里登录 Apple ID 小号，
   点安装 SideStore。
4. iPhone 上：设置 → 通用 → VPN 与设备管理 → 点你的 Apple ID → 信任；
   设置 → 隐私与安全性 → 开发者模式 → 打开（会重启一次）。
5. 打开 LocalDevVPN 点 Connect，再打开 SideStore 登录同一个 Apple ID，
   在 My Apps 里点 SideStore 旁边的天数续签一次，看到成功就说明通了。

详细图文可参考这篇自签教程（方法三就是 SideStore）：
https://twoyi.app/zh/install

### 第 3 步：把 ArgoSBX 装进手机

1. 把 `ArgoSBX-unsigned.ipa` 传到 iPhone（隔空投送、微信文件、网盘都行），
   存到「文件」App。
2. 打开 LocalDevVPN 点 Connect，再打开 SideStore → My Apps → 左上角 `+`，
   选中这个 IPA，用 Apple ID 小号签名安装。
3. 桌面出现「ArgoSBX部署」就装好了。
4. **每 7 天续签一次**：打开 LocalDevVPN → SideStore → My Apps →
   点 App 旁边的天数。续签不丢数据，忘了续签 App 会打不开，续上就恢复。

### 没有 Windows 怎么办

- 借一台 Windows 用 10 分钟完成第 2 步即可，之后全在手机上。
- 或者用 Sideloadly 在 Windows 上直接装 IPA（每次续签都要连电脑，不如 SideStore）。
- 实在没有电脑：只能走付费开发者账号 TestFlight（99 美元/年），
  或等系统支持免电脑自签的工具成熟。

## 使用

1. 点右上角 `+` 添加服务器：备注名、IP、SSH 端口、用户名、密码或私钥，
   可以先点「测试连接」。
2. 点进服务器，勾选要装的协议（端口留空 = 随机），按需填全局参数。
3. 点「一键部署」，App 会 SSH 上服务器执行，日志实时显示，
   节点信息和订阅链接在输出末尾，长按可复制，再导入小火箭/Clash 等客户端。
4. 已装过的服务器用下面的维护区：查看节点、重启、更新内核、调整并更新、卸载。
5. 也可以把别处生成的一键命令复制后点「解析并应用」，开关和参数会自动回填。

## 已知限制（v1）

- SSH host key 暂未做指纹固定校验（等同首次 ssh 时输入 yes）。
  在不可信网络下有中间人风险，后续版本加 TOFU 校验。
- 私钥只支持未加密的 OpenSSH 格式 Ed25519 / RSA。
- 编译还没在真机上验证过，第一次 Actions 构建如有报错，
  把日志发回来修。

<!-- build trigger 2026-12-26 -->

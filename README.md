# AutolifeDevTools

在已部署 AutoLife V3 的机器人上，用现场镜像打开独立的 ROS 2 / AI 开发终端。脚本和依赖可以跨会话保留。默认模式只使用 SDK 镜像，可直接运行 `ros2 topic`、`rclpy` 和 AutoLife 自定义消息客户端。

## 部署并读一条真机消息

在开发机上，先把下面的 `robot` 换成你的 SSH 别名。机器人需要 Bash、Python 3.9+、Docker、本地 SDK 镜像，以及当前用户的 Docker 使用权限。这套工具适配 AutoLife V3 容器部署的 Jazzy / Python 3.12 目录布局。

```bash
git clone https://github.com/hydvng/AutolifeDevTools.git
cd AutolifeDevTools
./install.sh --ssh robot
scp examples/read_status.py robot:robot-dev/work/
ssh robot '~/robot-dev/dev ros python /work/read_status.py'
```

最后一条命令订阅一次整机关节状态并输出话题名和时间戳。10 秒内没有消息会退出并报告话题名。开发容器连接真机 ROS 域，主动发布控制消息或调用动作服务会作用于真机。

如果代码已经在机器人上，直接在仓库里执行 `./install.sh`。默认安装到 `~/robot-dev`。仓库检出目录和安装目录应分开。使用单独目录试装的命令如下，路径是**机器人上的绝对路径**：

```bash
./install.sh --ssh robot --prefix /home/ubuntu/robot-dev-test
```

## 平时怎么开发

SSH 登录机器人，执行 `~/robot-dev/dev` 就能开始工作：

```bash
~/robot-dev/dev
ros2 topic list
ros2 interface show autolife_robot_srvs/srv/SetString
python /work/read_status.py
exit
```

| 你的脚本需要什么 | 命令 | 环境来源 |
|---|---|---|
| ROS、Robot SDK、自定义消息或服务类型 | `~/robot-dev/dev ros` | 当前发布清单里的 SDK 镜像；无需创建 Flow 或 AI 容器 |
| 导入 `autolife_robot_flow` | `~/robot-dev/dev flow` | 已部署 Flow 容器的镜像及现场配置 |
| PyTorch、AI SDK、GPU | `~/robot-dev/dev ai` | AI 镜像、已配置的 Capsule、provider 和权重 |
| 同时导入 AI、Flow，或读取 Flow 预置数据集 | `~/robot-dev/dev ai-flow` | AI 环境，加上 Flow 镜像里的包、`/flow-scripts` 和现场预置数据集 |

模式名后面可以直接跟命令和参数。下面三种调用分别适合查话题、运行本地文件、从开发机临时传入脚本：

```bash
# 前两条在机器人上执行
~/robot-dev/dev ros ros2 topic list
~/robot-dev/dev ros python /work/read_status.py

# 在开发机的仓库目录执行
ssh robot '~/robot-dev/dev ros python -' < examples/read_status.py
```

默认宿主机的 `~/robot-dev/work/` 对应容器内的 `/work/`，可以用编辑器或 SSH 直接改文件。已有项目也可以作为工作区，例如在机器人上的项目根目录运行 `ROBOT_DEV_WORKSPACE="$PWD" ~/robot-dev/dev ros`。这个目录会同时保存该工作区自己的 `.venvs/` 和 `.home/`。

### Python、Conda 和源码调试

进入开发环境时，工具使用该模式的基础 Python，自动创建或复用一个带 `--system-site-packages` 的开发 venv。ROS/Flow 使用镜像的 Robot Python，GPU 模式使用挂载的 Capsule Python。额外安装的依赖保存在工作区中。常用检查如下：

```bash
python -c 'import sys; print(sys.executable); print(sys.base_prefix)'
python -m pip --version
# 如果当前项目提供 requirements.txt
python -m pip install -r /work/requirements.txt
```

对于采用 `src/` 布局的项目，可以在容器内运行 `PYTHONPATH="/work/src:$PYTHONPATH" python /work/test.py`。用 `python -c 'import your_package; print(your_package.__file__)'` 检查实际加载的是工作区源码还是随镜像分发的包，把 `your_package` 替换成实际模块名。

**核对与正式组件的差异**：开发 venv 继承基础包，还能安装额外依赖。想直接使用组件的基础解释器，可以在模式名前加 `--base-python`：

```bash
~/robot-dev/dev --base-python flow python -c 'import sys; print(sys.executable)'
~/robot-dev/dev ai python -c 'import torch; print(torch.cuda.get_device_name(), torch.arange(5, device="cuda").sum().item())'
```

`--base-python` 仍会加载 ROS、现场配置和开发挂载，适合比对 import 或基础依赖。调用 ROS 服务时，客户端用自己的解释器，回调由服务端进程执行。开发 AI 脚本需要使用现场机型时，先 `import autolife_ai`，再导入 `autolife_ai_sdk.main`。

### 直接使用 Docker

如果希望自己执行 Docker 命令，可在机器人的终端打印**该模式实际解析出的命令**，检查镜像 ID、挂载和 ROS 环境变量，再复制执行：

```bash
~/robot-dev/dev --print-command ros
~/robot-dev/dev --print-command --base-python ai python -V
```

每次运行都会启动一个退出即清理的开发容器。生产配置、模型和输入相机缓冲区通过只读挂载复用，开发工作区可写。交互式 Bash 的历史保存在 `work/.home/.bash_history`。默认支持输入前缀后按 ↑ 查找；安装器优先保留已有的 `.bashrc`。

## 更新和回退

在开发机的检出目录执行：

```bash
git pull --ff-only
./install.sh --ssh robot
```

工具按内容保存到安装目录的 `.devtools/releases/`，通过 `.devtools/current` 切换。重复安装同一版本会复用已有文件。首次迁移独立版 `dev` / `env.bash` 时，原文件保存在 `.devtools/backups/`。更新保留工作区、已有虚拟环境和历史。机器人升级镜像后，新的镜像 ID 会选用新的 venv，项目依赖可以从自己的 requirements 文件恢复。

需要回退时，在开发机用 `git log --oneline` 找到已验证的提交，再从该提交重新部署到**同一个安装目录**：

```bash
read -rp '输入要恢复的 Git 提交号: ' revision
git worktree add --detach ../AutolifeDevTools-restore "$revision"
../AutolifeDevTools-restore/install.sh --ssh robot
```

## 现场条件和排查

| 现象 | 检查方法 |
|---|---|
| 找不到 SDK 镜像或发布清单 | 默认读取 `~/autolife-containers/release` 和对应发布目录的 `images.json`。也可设置 `ROBOT_DEV_SDK_IMAGE` 为已在本机的兼容 SDK 镜像。ROS 模式的配置源目录可通过 `ROBOT_DEV_CONFIG_DIR` 指定，需包含 `robot.env`、DDS XML、配置路径清单和 SDK 配置。 |
| 能执行 `ros2` 却看不到话题 | 在开发终端执行 `env | grep -E '^(ROS_DOMAIN_ID|RMW_IMPLEMENTATION|CYCLONEDDS_URI)='`，对照现场配置。工具使用 host 网络；可用 `ros2 topic list --no-daemon --spin-time 2` 重新发现。 |
| 普通 ROS 模式能用，AI 模式报缺挂载 | 检查正式 AI 容器的部署定义，以及 Capsule、provider、权重和 NVIDIA CDI 设备。工具复用已部署的视觉运行环境。组件模式能读取已停止容器的定义；调用业务服务时，对应服务进程要在线。 |
| `ai-flow` 报 image mount 错误 | 该模式需要 Docker 支持本地镜像子目录的只读挂载，并且 AI 部署要提供 Flow 预置数据集。已验证的组合为 Docker 29.1.3；需要 ROS 或纯 AI 时可直接用对应模式。 |
| 相机重启后看不到新帧 | AI 模式在启动时挂载当时存在的相机缓冲区。确认相机发布者已建立对应的 `/dev/shm/alshm_camera_*`，再重新进入开发容器。 |

## 验证工具本身

在仓库里运行 `python3 -m unittest discover -s tests -v`，可以离线验证安装迁移和 ROS 模式的参数。实机验证可从上面的单帧关节订阅开始。SDK 镜像、业务软件、机器人配置和模型由现场部署提供。

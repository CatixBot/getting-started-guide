# 🚀 Getting started guide

This guide walks you through building your own [**CatixBot**](https://github.com/CatixBot) - very simple 4-legged robot for your experiments with kinematics 🦾 and computer vision 📷 (_the project is under development_)

Choose where to start:

- **Develop on your workstation:** [install Docker](#install-docker), then
  [start the simulation](https://github.com/CatixBot/docker-compose#on-your-workstation).
- **Build the robot:** follow the components and assembly steps below, prepare
  the Raspberry Pi, then [install Docker](#install-docker) on it and
  [start the servo node](https://github.com/CatixBot/docker-compose#on-the-robot).

## Electronic components

These components are for assembling the physical robot.

1. Raspberry Pi equipped with Wi-Fi interface ([Raspberry Pi 3B or better](https://en.wikipedia.org/wiki/Raspberry_Pi#Model_comparison)) — runs the robot software and connects to the workstation
2. Monocular camera compatible with Raspberry Pi — captures images for computer vision (fisheye lenses are better for obstacle avoidance)
3. 8x MG90S servos — move the robot's eight joints
4. PCA9685 16-channel driver — generates control signals for the servos
5. MPU9250 IMU module — provides motion data for estimating the robot's orientation
6. 2x voltage regulators to power up separately:
    - PCA9685 connected with 8x servos
    - Raspberry Pi and other low current components

## Assemble robot

1. Print all parts provided in [3d-printing-model](https://github.com/CatixBot/3d-printing-model) repository
2. Assemble each part using screws
3. Install all electronic components on the top of the body

## Setup Raspberry Pi

### Install Raspberry Pi OS Lite (64-bit)

_A dedicated Wi-Fi network lets all robots keep the same network settings wherever that network is deployed._

1. Insert SD card (at least 16Gb is recommended)
2. Install [Raspberry Pi Imager](https://www.raspberrypi.com/software/)
3. Select Raspberry Pi 3 and use the custom image option to choose
   [Raspberry Pi OS Lite (64-bit), Debian Trixie](https://downloads.raspberrypi.com/raspios_lite_arm64/images/raspios_lite_arm64-2026-12-10/2026-12-10-raspios-trixie-arm64-lite.img.xz).
4. Write the image to the SD card. This replaces the card's contents; save any files you need first.
5. Download [user-data](Headless/user-data) for the robot's name and login,
   and [network-config](Headless/network-config) for its network settings
6. Set the hostname in [user-data](Headless/user-data): replace `01` in `catix-01`
   with your robot's serial number so that each robot has its own SSH name
7. Configure the Wi-Fi name, password and two-letter country code (`regulatory-domain`)
   in [network-config](Headless/network-config) for the network the robot will join
8. Before the first boot, replace both files in the root of the SD card's boot
   partition (`bootfs` in Raspberry Pi OS; `system-boot` in Ubuntu images).
   Keep the image's existing `meta-data` file.

This Raspberry Pi OS release supports [cloud-init](https://www.raspberrypi.com/news/cloud-init-on-raspberry-pi-os/),
which uses these files to configure the hostname and Wi-Fi on first boot.
The supplied `user-data` also enables SSH and I2C for the servo driver and IMU.

### Connect to the robot

Insert the SD card into the Pi and power it on. Once initial setup has finished,
open a terminal on your workstation and connect:

```bash
ssh catix@catix-01.local
```

Replace `01` with your robot's serial number. The password is `catix`.
If the hostname is not found, use the IP address shown by your router.

<details>
<summary>If the Pi is already configured and I2C is disabled</summary>

In the Pi's SSH terminal, run `sudo raspi-config`, enable I2C under
**Interface Options**, then reboot with `sudo reboot` and reconnect.
Editing `user-data` after first boot does not apply the configuration again.

</details>

## Install Docker

Run these steps on each machine that will run CatixBot containers: in a local
terminal on your workstation, or in the Pi's SSH terminal.

The script installs Docker Engine to run containers, Buildx to build their images,
and Compose to start services defined in Compose files. For new installations it supports
Ubuntu 22.04/24.04/26.04 and Debian 12/13 (including the selected Raspberry Pi OS).
A complete existing Docker installation is retained. Other operating systems and
32-bit installations are not supported.

1. Install Git to download project repositories, then run the Docker setup.
   The example keeps the repositories together in `~/CatixBot`:
    ```bash
    sudo apt update
    sudo apt install -y git
    mkdir -p ~/CatixBot
    cd ~/CatixBot
    git clone https://github.com/CatixBot/getting-started-guide.git
    cd getting-started-guide
    sudo ./setup.sh
    ```
2. If setup added your user to the Docker group, start a new login session so
   that the new permissions take effect:
   on the workstation, sign out of your user session and sign back in;
   on the Pi, leave SSH with `exit` and reconnect.
3. Run Docker's test container:
    ```bash
    docker run hello-world
    ```
   If it prints `Hello from Docker!`, Docker is ready.

Continue with the [development environment on your workstation](https://github.com/CatixBot/docker-compose#on-your-workstation)
or [start the servo node on the robot](https://github.com/CatixBot/docker-compose#on-the-robot).

<details>
<summary>If Docker does not start</summary>

Check the service status:

```bash
systemctl status docker
```

If the service has failed, view its logs:

```bash
journalctl -fu docker
```

</details>

<details>
<summary>Installation options</summary>

From the `getting-started-guide` directory, run `sudo ./setup.sh --check` to verify
an existing installation without changing it.
When running directly as root, specify the user: `./setup.sh --user catix`.

Instead of logging out and back in after installation, you can reboot with
`sudo reboot` and reconnect when the Pi is ready.

</details>

<details>
<summary>Manage Docker from your workstation</summary>

Use a Docker SSH context to inspect the Pi's containers from your workstation.
After installing Docker on both machines, run the commands below in your
workstation's terminal, replacing `01` with your robot's serial number:

If you do not have an SSH key yet, create one with `ssh-keygen -t ed25519`
before the following commands. The key lets Docker connect over SSH without
asking for a password each time.

```bash
ssh-copy-id catix@catix-01.local
docker context create catix-01 --docker host=ssh://catix@catix-01.local
docker --context catix-01 ps
```

Password login remains available. No Docker TCP port is needed.

</details>

## Set up VS Code (optional)

Use VS Code to edit project files and manage containers. You can open local
checkouts on your workstation or connect to the Pi to work with its files.

1. Install the latest version of [VS Code](https://code.visualstudio.com/)
2. To edit files on the Pi over SSH, add the [Remote Development](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.vscode-remote-extensionpack) extension set
3. To manage containers in VS Code, add the [Docker](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-docker) extension
4. When working on the Pi, connect using [Remote-SSH](https://code.visualstudio.com/docs/remote/ssh).
   You can run Docker commands in its remote terminal and install the Docker
   extension in that remote workspace.
5. Open the Docker view to manage the robot's images and containers, including
   ROS/ROS2 nodes running as containers.

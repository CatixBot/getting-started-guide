# 🚀 Getting started guide

This guide walks you through building your own [**CatixBot**](https://github.com/CatixBot) - very simple 4-legged robot for your experiments with kinematics 🦾 and computer vision 📷 (_the project is under development_)

## Electronic components

1. Raspberry Pi equipped with Wi-Fi interface ([Raspberry Pi 3B or better](https://en.wikipedia.org/wiki/Raspberry_Pi#Model_comparison))
2. Monocular camera compatible with Raspberry Pi (fisheye lenses are better for obstacle avoidance)
3. 8x MG90S servos
4. PCA9685 16-channel driver
5. MPU9250 IMU module
6. 2x voltage regulators to power up separately:
    - PCA9685 connected with 8x servos
    - Raspberry Pi and other low current components

## Assemble robot

1. Print all parts provided in [3d-printing-model](https://github.com/CatixBot/3d-printing-model) repository
2. Assemble each part using screws
3. Install all electronic components on the top of the body

## Setup Raspberry Pi

### Install Raspberry Pi OS Lite (64-bit)

_It is convenient to set up separate Wi-Fi network first. Then, in any place where such a network will be deployed, robots are always guaranteed to share the same environment without additional settings_

1. Insert SD card (at least 16Gb is recommended)
2. Install [Raspberry Pi Imager](https://www.raspberrypi.com/software/)
3. Select Raspberry Pi 3 and use the custom image option to choose
   [Raspberry Pi OS Lite (64-bit), Debian Trixie](https://downloads.raspberrypi.com/raspios_lite_arm64/images/raspios_lite_arm64-2026-12-10/2026-12-10-raspios-trixie-arm64-lite.img.xz).
4. Write the image to the SD card. This replaces the card's contents; save any files you need first.
5. Download [user-data](Headless/user-data) and [network-config](Headless/network-config)
6. Update hostname in [user-data](Headless/user-data), where '01' should be replaced by 'serial number' of your robot
7. Configure the Wi-Fi name, password and two-letter country code (`regulatory-domain`)
   in [network-config](Headless/network-config) for the network the robot will join
8. Before the first boot, replace both files in the root of the SD card's boot
   partition (`bootfs` in Raspberry Pi OS; `system-boot` in Ubuntu images).
   Keep the image's existing `meta-data` file.

This Raspberry Pi OS release supports [cloud-init](https://www.raspberrypi.com/news/cloud-init-on-raspberry-pi-os/),
which uses these files to configure the hostname and Wi-Fi on first boot.

### Connect to the robot

After the first boot, open a terminal on your workstation and connect:

```bash
ssh catix@catix-01.local
```

Replace `01` with your robot's serial number. The password is `catix`.
If the hostname is not found, use the IP address shown by your router.

### Install Docker

Run the following steps in the Pi's SSH terminal. The same setup script also works
on your workstation. It installs Docker Engine,
the Compose plugin and Buildx on Ubuntu 22.04/24.04/26.04 or Debian 12/13
(including the selected Raspberry Pi OS). A complete existing Docker installation
is retained. Other operating systems and 32-bit installations are not supported.

1. Clone this repository and run the setup script. Install Git first if needed:
    ```bash
    sudo apt update
    sudo apt install -y git
    git clone https://github.com/CatixBot/getting-started-guide.git
    cd getting-started-guide
    sudo ./setup.sh
    ```
2. Leave the SSH session with `exit`, then reconnect so that your Docker group
   membership takes effect.
3. Check that Docker works:
    ```bash
    docker run hello-world
    ```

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

To verify an existing installation without changing it, run `sudo ./setup.sh --check`.
When running directly as root, specify the user: `./setup.sh --user catix`.

Instead of logging out and back in after installation, you can reboot with
`sudo reboot` and reconnect when the Pi is ready.

</details>

<details>
<summary>Manage Docker from your workstation</summary>

To manage Docker on the Pi directly from your workstation, set up an SSH context
after installing Docker on both machines. Use your robot's hostname:

```bash
ssh-copy-id catix@catix-01.local
docker context create catix-01 --docker host=ssh://catix@catix-01.local
docker --context catix-01 ps
```

If you do not have an SSH key yet, create one with `ssh-keygen -t ed25519` before
`ssh-copy-id`. Password login remains available. No Docker TCP port is needed.

</details>

### Set up VS Code (optional)

1. Install the latest version of [VS Code](https://code.visualstudio.com/)
2. Add [Remote Development](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.vscode-remote-extensionpack) extension set
3. Add [Docker](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-docker) extension
4. Connect to the Pi using [Remote-SSH](https://code.visualstudio.com/docs/remote/ssh).
   You can run Docker commands in its remote terminal and install the Docker
   extension in that remote workspace.
5. Open the Docker view to manage the robot's images and containers, including
   ROS/ROS2 nodes running as containers.

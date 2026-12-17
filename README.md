# 🚀 Getting started guide

This guide walks you through building your own [**CatixBot**](https://github.com/CatixBot) - very simple 4-legged robot for your experiments with kinematics 🦾 and computer vision 📷 (_the project is under development_)

## About this guide

To build the physical robot, [assemble it](#assemble-robot),
[prepare the Pi](#setup-raspberry-pi), [calibrate the servos](#calibrate-the-servos)
and [check the first movement](#check-the-first-movement).

[Gazebo simulation](#run-the-simulation) is optional. Use it to test new
algorithms on your workstation in a software-in-the-loop (SIL) setup.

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
    docker run --rm hello-world
    ```
   If it prints `Hello from Docker!`, Docker is ready.

For SIL testing, continue with [Run the simulation](#run-the-simulation)
once Docker is ready on your workstation. For the physical robot, continue
with [Start the robot](#start-the-robot) once Docker is ready on both machines.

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
an existing installation without changing it. The check reports the Docker,
Compose and Buildx versions and checks that TCP port 2375 is closed.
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
docker --context catix-01 info --format '{{.Name}}'
docker --context catix-01 ps
```

Password login remains available. No Docker TCP port is needed.

</details>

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

1. Print the [STL parts](https://github.com/CatixBot/3d-printing-model/tree/main/simulation/meshes).
2. Use the exploded view to assemble the four legs with their servos and
   screws. Mount the electronics on top of the body.
3. Connect the servos to PCA9685 channels 0–7 in the
   [servo order](https://github.com/CatixBot/node-servo-control#servo-order).
   The default software configuration uses the same numbers for servo indices
   and driver channels.

![Exploded CAD view of a CatixBot leg](https://raw.githubusercontent.com/CatixBot/3d-printing-model/2d323dfedfc75ae4743606090e345aea5f1e529e/docs/images/leg_assembly.png)

With power disconnected, wire the PCA9685 breakout to the Pi as shown below.
The pin numbers refer to the Pi's 40-pin header. See the
[Raspberry Pi header pinout](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#gpio-and-the-40-pin-header)
and the [PCA9685 wiring photo](https://learn.adafruit.com/adafruit-16-channel-servo-driver-with-raspberry-pi/hooking-it-up).

| Pi pin | PCA9685 pin |
| --- | --- |
| 1 (3.3 V) | VCC |
| 3 (SDA) | SDA |
| 5 (SCL) | SCL |
| 6 (GND) | GND |

Use the separate regulated servo supply for `V+` and connect its ground to
the breakout's `GND`. Check the signal, power and ground labels before plugging
in the servos. The driver expects the default I2C address `0x40`.
See the [PCA9685 pinout](https://learn.adafruit.com/16-channel-pwm-servo-driver/pinouts).

The camera and IMU can be added later. The first servo movement uses only
the Pi, PCA9685 and servos.

## Setup Raspberry Pi

### Install Raspberry Pi OS Lite (64-bit)

_A dedicated Wi-Fi network lets all robots keep the same network settings wherever that network is deployed._

1. Insert SD card (at least 16Gb is recommended)
2. Install [Raspberry Pi Imager](https://www.raspberrypi.com/software/)
3. Select Raspberry Pi 3 and use the custom image option. On the
   [official downloads page](https://www.raspberrypi.com/software/operating-systems/),
   choose **Raspberry Pi OS Lite** under **Raspberry Pi OS (64-bit)** (Debian Trixie).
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
The supplied `user-data` also enables SSH and I2C for the servo driver and IMU,
and disables automatic OS updates. You can still update packages manually.

### Connect to the robot

Insert the SD card into the Pi and power it on. Give the Pi time to finish
its first boot and restart automatically. Then open a terminal on your
workstation and connect.

```bash
ssh catix@catix-01.local
```

Replace `01` with your robot's serial number. The password is `catix`.
If the hostname is not found, use the IP address shown by your router.

In the Pi's SSH terminal, check that your user can access the I2C bus before
starting the robot.

```bash
test -r /dev/i2c-1 && test -w /dev/i2c-1 && echo "I2C is ready"
```

If you see `I2C is ready`, continue to [Install Docker](#install-docker).

<details>
<summary>If I2C is missing or inaccessible</summary>

In the Pi's SSH terminal, run `sudo raspi-config`, enable I2C under
**Interface Options**, then reboot with `sudo reboot` and reconnect.
Editing `user-data` after first boot does not apply the configuration again.

If `/dev/i2c-1` exists but your login cannot access it, run
`sudo usermod -aG i2c "$USER"` on the Pi, then disconnect and reconnect over SSH.
Run the I2C check again before continuing.

</details>

## Start the robot

If Gazebo is running, stop it before working with the physical servos. The
simulation and the robot listen to the same ROS topics. Keep both machines on
the same local network and use the same ROS domain (62 by default).

After [installing Docker on the Pi](#install-docker), open an SSH terminal
connected to the Pi. Download the launcher there and start the servo node:

```bash
mkdir -p ~/CatixBot
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
./run.sh robot
```

The first run builds the servo package and messages. Wait for
`Servo backend: hardware` in the terminal and leave the node running.

## Calibrate the servos

On the **workstation**, open a terminal in its own `~/CatixBot/docker-compose`
directory:

```bash
./run.sh calibrate-servos
```

Support the robot with its legs clear of the surface. Follow the
[calibration steps with screenshots](https://github.com/CatixBot/ServoCalibrationTool#servocalibrationtool)
for all eight servos. Match each index to the
[servo order](https://github.com/CatixBot/node-servo-control#servo-order).
Click **Save on robot** and wait for confirmation. The file is saved as
`calibration/servo-calibration.yaml` in the Pi's `docker-compose` directory.

<details>
<summary>If the workstation cannot reach the robot</summary>

Run `./run.sh client ros2 node list` in the workstation's `docker-compose`
directory. Look for `/servo_node`. If it is missing, check that the node is
still running on the Pi and both machines are on the same local network and
ROS domain.

</details>

## Check the first movement

Click **Drop All Channels** in the calibration window. On the Pi, stop the
node with `Ctrl+C` and run `./run.sh robot` again. It loads the saved file
automatically.

Keep the legs clear. In the workstation tool, select a servo, set a known angle
within its calibrated travel and check **Enable angle control** under
**Test angle**. On the first command after startup, the other joints are also
sent their zero setpoints. Check the movement, then click
**Drop All Channels** before stopping the node when you finish.

Gazebo movement and calibration save and reload have been checked in Docker.
The complete workflow on a physical robot and the Pi 3B runtime still need
verification.

## Run the simulation

Use Gazebo for software-in-the-loop (SIL) testing. Run the control software on
your workstation and send commands to the simulated robot to check how an
algorithm behaves before running it on hardware. The manual angle command
below checks that the simulation is receiving commands.

Use a local Linux desktop with X11 or XWayland and Docker with Buildx.
If you already cloned `docker-compose` for the robot, open that directory
and run `./run.sh sim`. Otherwise, open a workstation terminal and run
these commands.

```bash
mkdir -p ~/CatixBot
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
./run.sh sim
```

The first run downloads the sources and builds the packages. Wait for the
robot to settle on the ground. In a second workstation terminal, open
`~/CatixBot/docker-compose` and command servo 0, the upper joint of the
front left leg, to move to 0.03 radians (about 1.7°).

```bash
./run.sh client ros2 topic pub --once /Catix/Servo catix_messages/msg/ServoState \
  "{servo_index: 0, rotate_angle: 0.03}"
```

Watch the joint move. Run the same command with `0.0` in place of `0.03`
to return it to zero. Press `Ctrl+C` in the Gazebo terminal to stop it.

The [servo node guide](https://github.com/CatixBot/node-servo-control#usage)
shows how to send one command to several joints. The
[model preview](https://github.com/CatixBot/3d-printing-model#ros-2-model-preview)
lets you inspect joint travel with sliders.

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

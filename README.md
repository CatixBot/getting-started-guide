# 🚀 Getting started guide

This guide walks you through building your own [**CatixBot**](https://github.com/CatixBot) - very simple 4-legged robot for your experiments with kinematics 🦾 and computer vision 📷 (_the project is under development_)

## About this guide

To build the physical robot, [assemble it](#assemble-robot),
[prepare the Pi](#setup-raspberry-pi), [calibrate the servos](#calibrate-the-servos)
and [check the first movement](#check-the-first-movement).

[Gazebo simulation](#run-the-simulation) is optional. Use it to test new
algorithms on your workstation in a software-in-the-loop (SIL) setup.

## Install Docker

For Gazebo, run the Docker setup in a local terminal on your workstation.
For the physical robot, run the Docker setup on the workstation and in an
SSH terminal connected to the Raspberry Pi.

The `getting-started-guide/setup.sh` script installs Docker Engine to run
containers, Buildx to build images and Compose to start services defined in
Compose files. For new installations, `setup.sh` supports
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
2. If `setup.sh` added your user to the `docker` group, start a new login
   session before running Docker. On the workstation, sign out and sign back
   in. On the Raspberry Pi, leave SSH with `exit` and reconnect.
3. Run the `hello-world` container on each machine where you installed Docker.
    ```bash
    docker run --rm hello-world
    ```
   If `hello-world` prints `Hello from Docker!`, Docker is ready on that machine.

For SIL testing, continue with [Run the simulation](#run-the-simulation)
once Docker is ready on your workstation. For the physical robot, continue
with [Start the robot](#start-the-robot) once Docker is ready on the
workstation and the Raspberry Pi.

<details>
<summary>If Docker does not start</summary>

On the machine where Docker failed to start, check the `docker` service.

```bash
systemctl status docker
```

If `docker` has failed, view its logs.

```bash
journalctl -fu docker
```

</details>

<details>
<summary>Installation options</summary>

From the `getting-started-guide` directory, run `sudo ./setup.sh --check` to verify
an existing installation without changing it. The check reports the Docker,
Compose and Buildx versions and checks that TCP port 2375 is closed.
If you run `setup.sh` from a root shell on the Raspberry Pi, specify the
robot account with `./setup.sh --user catix`.

On the Raspberry Pi, you can also refresh Docker group permissions with
`sudo reboot`. Reconnect over SSH when the Raspberry Pi is ready.

</details>

<details>
<summary>Manage Docker from your workstation</summary>

Use a Docker SSH context to inspect the Pi's containers from your workstation.
After installing Docker on the workstation and the Raspberry Pi, run the
commands below in the workstation terminal. Replace `01` with your robot's
serial number in the hostname and Docker context name.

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
6. Two switching voltage regulators.
    - Servo regulator for the eight MG90S servos through PCA9685 `V+`.
    - Electronics regulator for the Raspberry Pi, MPU9250 and PCA9685 logic.

## Assemble robot

1. Print the [STL parts](https://github.com/CatixBot/3d-printing-model/tree/main/simulation/meshes).
2. Use the exploded view to assemble the four legs with their servos and
   screws. Mount the electronics on top of the body.
3. Connect the servos to PCA9685 channels 0–7 in the
   [servo order](https://github.com/CatixBot/node-servo-control#servo-order).
   The default software configuration uses the same numbers for servo indices
   and driver channels.

![Exploded CAD view of a CatixBot leg](https://raw.githubusercontent.com/CatixBot/3d-printing-model/2d323dfedfc75ae4743606090e345aea5f1e529e/docs/images/leg_assembly.png)

### Power the electronics and servos

Check the output voltages of the servo regulator and the electronics
regulator before connecting the Raspberry Pi 3B, PCA9685 and MPU9250.
Disconnect power before wiring.

- **Servo regulator.** Connect its positive output to the PCA9685 screw
  terminal marked `V+` and its negative output to the adjacent `GND`.
  Set the voltage for the servos you have. TowerPro specifies 4.8 V for
  its MG90S. [MG90S specifications](https://towerpro.com.tw/product/mg90s-3/) ·
  [PCA9685 pinout](https://learn.adafruit.com/16-channel-pwm-servo-driver/pinouts)
- **Electronics regulator.** Supply the Pi 3B through its micro-USB power
  input. Raspberry Pi recommends 5.1 V and 2.5 A for the Pi 3. The MPU9250
  and the PCA9685 logic share the electronics regulator with the Pi 3B.
  Use Raspberry Pi pin 1 (3.3 V) for the PCA9685 `VCC` and for the
  MPU9250 power input if it accepts 3.3 V. If the MPU9250 breakout needs
  a different input voltage, derive that voltage from the electronics regulator.
  [Raspberry Pi power requirements](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#power-supply)

Connect the servo regulator ground, electronics regulator ground,
Raspberry Pi `GND`, PCA9685 `GND` and MPU9250 `GND` together.
Keep the regulators' positive outputs separate. Wire the servo regulator
directly to the PCA9685 `V+` and `GND` screw terminals so servo current
stays out of the Raspberry Pi power wiring.

### Connect PCA9685 and MPU9250 to Raspberry Pi I2C

PCA9685 and MPU9250 share the Raspberry Pi's `SDA` and `SCL` lines.
Use 3.3 V logic on `SDA` and `SCL`, including the pull-ups on the PCA9685
and MPU9250 boards. The pin numbers below refer to the physical positions
on the Raspberry Pi's 40-pin header.
[Raspberry Pi header pinout](https://www.raspberrypi.com/documentation/computers/raspberry-pi.html#gpio-and-the-40-pin-header) ·
[PCA9685 wiring photo](https://learn.adafruit.com/adafruit-16-channel-servo-driver-with-raspberry-pi/hooking-it-up)

Run one wire from Raspberry Pi pin 3 (`SDA`) and split it to PCA9685 `SDA`
and MPU9250 `SDA`. Run another wire from pin 5 (`SCL`) and split it to
PCA9685 `SCL` and MPU9250 `SCL`. Use a separate breadboard row or a
one-to-two splitter for each signal.
[How I2C devices share a bus](https://learn.adafruit.com/working-with-i2c-devices/terminology)

| Pi pin | PCA9685 module | MPU9250 module |
| --- | --- | --- |
| 1 (3.3 V) | `VCC` for the controller logic | Power input, if rated for 3.3 V |
| 3 (SDA) | `SDA` | `SDA` on the main bus |
| 5 (SCL) | `SCL` | `SCL` on the main bus |
| 6 (GND) | `GND` | `GND` |

Use the labels on the PCA9685 and MPU9250 boards to identify their pins.
Check the signal, power and ground positions on the PCA9685 servo headers
before plugging in the MG90S servos.
The servo driver expects the PCA9685 at I2C address `0x40`. The MPU9250
uses `0x68` or `0x69` depending on how the module sets `AD0`.
[MPU9250 datasheet](https://invensense.tdk.com/wp-content/uploads/2015/02/PS-MPU-9250A-01-v1.1.pdf)

The camera and MPU9250 can be added later. The first servo movement uses
only the Raspberry Pi, PCA9685 and MG90S servos.

## Setup Raspberry Pi

### Install Raspberry Pi OS Lite (64-bit)

_A dedicated Wi-Fi network lets all robots keep the same network settings wherever that network is deployed._

1. Insert SD card (at least 16Gb is recommended)
2. Install [Raspberry Pi Imager](https://www.raspberrypi.com/software/)
3. In Raspberry Pi Imager, select Raspberry Pi 3 and use the custom image option. On the
   [official downloads page](https://www.raspberrypi.com/software/operating-systems/),
   choose **Raspberry Pi OS Lite** under **Raspberry Pi OS (64-bit)** (Debian Trixie).
4. Write the image to the SD card. This replaces the card's contents; save any files you need first.
5. Download [user-data](Headless/user-data) for the robot's name and login,
   and [network-config](Headless/network-config) for its network settings
6. Set the hostname in [user-data](Headless/user-data): replace `01` in `catix-01`
   with your robot's serial number so that each robot has its own SSH name
7. Configure the Wi-Fi name, password and two-letter country code (`regulatory-domain`)
   in [network-config](Headless/network-config) for the network the robot will join
8. Before the Raspberry Pi's first boot, copy the edited `user-data` and
   `network-config` to the root of the SD card's boot partition, replacing
   the existing copies.
   Raspberry Pi OS labels the partition `bootfs`. Ubuntu images label it
   `system-boot`. Keep the existing `meta-data` file.

Raspberry Pi OS Lite (64-bit, Debian Trixie) uses
[cloud-init](https://www.raspberrypi.com/news/cloud-init-on-raspberry-pi-os/)
to read the hostname from `user-data` and the Wi-Fi settings from
`network-config` on first boot. The supplied `user-data` also enables SSH
and I2C for the PCA9685 and MPU9250, and disables automatic OS updates.
You can still update packages manually.

### Connect to the robot

Insert the SD card into the Pi and power it on. Give the Pi time to finish
its first boot and restart automatically. Then open a terminal on your
workstation and connect.

```bash
ssh catix@catix-01.local
```

Replace `01` with your robot's serial number. The password is `catix`.
If the hostname is not found, use the IP address shown by your router.

In the Raspberry Pi's SSH terminal, check that the `catix` account can
read and write `/dev/i2c-1` before starting `servo_node`.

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

Stop Gazebo before working with the physical MG90S servos. The CatixBot
simulation in Gazebo and `servo_node` on the Raspberry Pi receive commands on
the same ROS topics. Keep the workstation and the Raspberry Pi on the same
local network and use the same ROS domain (62 by default).

After [installing Docker on the Pi](#install-docker), open an SSH terminal
connected to the Raspberry Pi. Clone `docker-compose` onto the Raspberry Pi
and start `servo_node` in hardware mode.

```bash
mkdir -p ~/CatixBot
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
./run.sh robot
```

On the first run, `./run.sh robot` builds `servo_node` and `catix_messages`.
Wait for `Servo backend: hardware` in the Raspberry Pi's SSH terminal and
leave `servo_node` running there.

## Calibrate the servos

On the **workstation**, clone `docker-compose` if you do not have a local copy.

```bash
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
```

Open ServoCalibrationTool from the workstation's `docker-compose` directory.

```bash
cd ~/CatixBot/docker-compose
./run.sh calibrate-servos
```

Support the robot with its legs clear of the surface. Follow the ServoCalibrationTool
[calibration steps with screenshots](https://github.com/CatixBot/ServoCalibrationTool#servocalibrationtool)
for all eight MG90S servos. Match each servo index to the
[servo order](https://github.com/CatixBot/node-servo-control#servo-order).
ServoCalibrationTool accepts measured angles from 0° to 180°. Use the
[servo node's calibration interface](https://github.com/CatixBot/node-servo-control#calibration)
to enter negative calibration points.
Click **Save on robot** in ServoCalibrationTool and wait for confirmation.
`servo_node` saves the calibration to
`~/CatixBot/docker-compose/calibration/servo-calibration.yaml` on the Raspberry Pi.

<details>
<summary>If the workstation cannot reach the robot</summary>

Run `./run.sh client ros2 node list` in the workstation's `docker-compose`
directory. If `/servo_node` is missing from the list, check that
`./run.sh robot` is still running on the Raspberry Pi and that the
workstation and Raspberry Pi are on the same local network and ROS domain.

</details>

## Check the first movement

Click **Drop All Channels** in ServoCalibrationTool. In the Raspberry Pi's
SSH terminal, stop `servo_node` with `Ctrl+C` and run `./run.sh robot` again.
`servo_node` automatically loads `calibration/servo-calibration.yaml`.

Keep the legs clear. In ServoCalibrationTool on the workstation, select a
servo, set an angle within that servo's calibrated travel and check
**Enable angle control** under **Test angle**. On the first command after
startup, `servo_node` also sends a zero setpoint to the seven other servos.
Check the movement, then click **Drop All Channels** in ServoCalibrationTool
before stopping `servo_node` on the Raspberry Pi.

After the first movement check, follow [Stand on four feet](#stand-on-four-feet)
to try the standing pose.

Gazebo movement and calibration save and reload have been checked in Docker.
The Pi 3B client has been tested with Gazebo on the workstation. The full
calibration and movement workflow with the physical PCA9685 and MG90S servos
still needs verification.

## Run the simulation

Use Gazebo for software-in-the-loop (SIL) testing. Run the control software on
your workstation and send commands to the simulated robot to check how an
algorithm behaves before running it on hardware. The manual angle command
below checks that the simulation is receiving commands.

On your workstation, use a Linux desktop with X11 or XWayland and Docker with
Buildx. If you have already cloned `docker-compose` on the workstation, run
`./run.sh sim` from your local copy. Otherwise, clone `docker-compose` and
start Gazebo.

```bash
mkdir -p ~/CatixBot
cd ~/CatixBot
git clone https://github.com/CatixBot/docker-compose.git
cd docker-compose
./run.sh sim
```

On the first run, `./run.sh sim` fetches the source code and builds the
simulation packages. Wait for the CatixBot model to settle on the ground in Gazebo.
In a second workstation terminal, open
`~/CatixBot/docker-compose` and command servo 0, the upper joint of the
front left leg, to move to 0.03 radians (about 1.7°).

```bash
./run.sh client ros2 topic pub --once /Catix/Servo catix_messages/msg/ServoState \
  "{servo_index: 0, rotate_angle: 0.03}"
```

Watch the front left upper joint in Gazebo. Run the same command with `0.0`
in place of `0.03` to return servo 0 to zero. Try the
[standing pose](#stand-on-four-feet) while Gazebo is running. Press `Ctrl+C`
in the terminal where `./run.sh sim` is running to close Gazebo.

The [model preview](https://github.com/CatixBot/3d-printing-model#ros-2-model-preview)
lets you inspect joint travel with sliders.

## Stand on four feet

Use the [standing pose service](https://github.com/CatixBot/node-servo-control#standing-pose)
once the model has settled in Gazebo or the calibrated `servo_node` is running
on the Raspberry Pi. On the physical robot, use the model's zero pose and
angle directions for calibration. Check the motion with the body supported
and the legs clear before trying it on a flat surface. The standing pose was
verified in Gazebo. Standing on a physical CatixBot still needs verification.

## Set up VS Code (optional)

Use VS Code to edit project files and manage containers. You can open local
checkouts on your workstation or connect to the Pi to work with its files.

1. Install the latest version of [VS Code](https://code.visualstudio.com/)
2. To edit files on the Pi over SSH, add the [Remote Development](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.vscode-remote-extensionpack) extension set
3. To manage containers in VS Code, add the [Docker](https://marketplace.visualstudio.com/items?itemName=ms-azuretools.vscode-docker) extension
4. When working on the Pi, connect using [Remote-SSH](https://code.visualstudio.com/docs/remote/ssh).
   Use the Remote-SSH terminal to run Docker commands on the Raspberry Pi.
   Install the Docker extension in the Remote-SSH workspace.
5. Open the Docker view to manage images and containers on the Raspberry Pi.

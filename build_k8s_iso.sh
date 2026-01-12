#!/bin/bash
##########
### install dependencies
sudo apt update
sudo apt install -y live-build debootstrap squashfs-tools xorriso curl gnupg

##########
mkdir debian-k8s-iso && cd debian-k8s-iso
lb config \
  --distribution bookworm \
  --architectures amd64 \
  --binary-images iso-hybrid \
  --memtest none \
  --apt-indices false \
  --firmware-chroot false \
  --firmware-binary false \
  --debootstrap-options "--variant=minbase" \
  --image-name live \
  --debian-installer false \
  --archive-areas "main" \
  --source false \
  --updates false
  # --apt-recommends false 

##########

# mkdir
xargs -t -L 1 mkdir -p < ../infra/dirs.txt

# copy files
xargs -a ../infra/files.txt -n 2 cp --

# get k8s release.key 
curl -fsSL http://repo.local:8081/mirrors/pkgs.k8s.io/core/stable/v1.33/deb/Release.key | sudo gpg --dearmor -o config/archives/kubernetes.gpg

# cleanup chmod
chmod +x config/hooks/live/cleanup.hook.chroot

# k8s-init chmod
chmod +x config/includes.chroot/usr/local/bin/k8s-init.sh

# build ISO
sudo lb build




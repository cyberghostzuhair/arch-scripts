#!/bin/bash
set -e

# === CONFIG ===
DISK="/dev/sda"
HOSTNAME="dell-inspiron"
USERNAME="cyberghost"
PASSWORD="zuhairhacker"
TIMEZONE="Asia/Colombo"
SWAPSIZE="2G"

# === WARNINGS ===
echo "⚠️ WARNING: This will ERASE $DISK completely!"
read -p "Press ENTER to continue or CTRL+C to abort..."

# === Partitioning ===
echo ">>> Partitioning $DISK..."
sgdisk -Z ${DISK}  # zap disk
sgdisk -n 1:0:+512M -t 1:ef00 -c 1:"EFI System" ${DISK}
sgdisk -n 2:0:0 -t 2:8300 -c 2:"Linux root" ${DISK}

EFI="${DISK}1"
ROOT="${DISK}2"

mkfs.fat -F32 ${EFI}
mkfs.ext4 -F ${ROOT}

mount ${ROOT} /mnt
mkdir -p /mnt/boot
mount ${EFI} /mnt/boot

# === Base System ===
echo ">>> Installing base system..."
pacstrap /mnt base linux linux-firmware networkmanager vim sudo git intel-ucode

genfstab -U /mnt >> /mnt/etc/fstab

arch-chroot /mnt /bin/bash <<EOF
set -e

# Time & locale
ln -sf /usr/share/zoneinfo/$TIMEZONE /etc/localtime
hwclock --systohc
sed -i 's/^#en_US.UTF-8/en_US.UTF-8/' /etc/locale.gen
locale-gen
echo 'LANG=en_US.UTF-8' > /etc/locale.conf

# Hostname
echo '$HOSTNAME' > /etc/hostname
cat >> /etc/hosts <<EOL
127.0.0.1   localhost
::1         localhost
127.0.1.1   $HOSTNAME.localdomain $HOSTNAME
EOL

# Root password
echo "root:$PASSWORD" | chpasswd

# User setup
useradd -m -G wheel -s /bin/bash $USERNAME
echo "$USERNAME:$PASSWORD" | chpasswd
sed -i 's/^# %wheel ALL=(ALL:ALL) ALL/%wheel ALL=(ALL:ALL) ALL/' /etc/sudoers

# Bootloader
pacman -S --noconfirm grub efibootmgr
grub-install --target=x86_64-efi --efi-directory=/boot --bootloader-id=GRUB
grub-mkconfig -o /boot/grub/grub.cfg

# Enable services
systemctl enable NetworkManager

# Swap file
fallocate -l $SWAPSIZE /swapfile
chmod 600 /swapfile
mkswap /swapfile
echo '/swapfile none swap defaults 0 0' >> /etc/fstab
swapon /swapfile
EOF

echo ">>> Installation complete! You can now reboot."

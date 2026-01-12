#!/bin/bash
set -e

# restart network 
systemctl restart networking

# update ca certs
/usr/sbin/update-ca-certificates

sleep 5s

# add user and configure ssh
# useradd -G sudo -m -p "$(openssl passwd -1 'P@ssw0rd')"  demouser
# sed -i 's/PasswordAuthentication no/PasswordAuthentication yes/g' /etc/ssh/sshd_config
# systemctl restart ssh

# disable swap
swapoff -a

# pull images
kubeadm config images pull --config /etc/kubeadm-config.yaml

# Initialize cluster

kubeadm init --config /etc/kubeadm-config.yaml

# Configure kubectl

while [ ! -f /etc/kubernetes/admin.conf ]; do
  echo "admin.conf not found, wait 5 sec"
  sleep 5
done

mkdir -p /root/.kube
cp /etc/kubernetes/admin.conf /root/.kube/config

# add Flannel
kubectl --kubeconfig=/etc/kubernetes/admin.conf apply -f /opt/manifests/kube-flannel.yml


while [ $(kubectl get nodes | grep -c "Ready") -eq 1 ]; do
  echo "Node is not ready, wait 10 sec"
  sleep 10
done

# untaint node
kubectl --kubeconfig=/etc/kubernetes/admin.conf taint nodes debian node-role.kubernetes.io/control-plane:NoSchedule-

# Deploy pod manifest if present
if [ -f /opt/manifests/demo-pod.yaml ]; then
  kubectl --kubeconfig=/etc/kubernetes/admin.conf apply -f /opt/manifests/demo-pod.yaml
fi
###
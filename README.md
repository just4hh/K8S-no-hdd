Kubernetes без HDD

Привет. Я devops-разработчик, последнее время в основном занимаюсь инфраструктурными вопросами. Периодически у меня возникает необходимость создавать эфемерные кластера и ноды кубернетес для демонстрации работы компоненты приложений в недоверенной среде. Поэтому я написал скрипт для сборки live ISO образа с kubernetes и развертыванием в нем приложения. Достаточно загрузить виртуалку с данного ISO и можно пользоваться.
Если интересны подробности, то добро пожаловать под кат.


TL;DR ссылка на github с готовым кодом: https://github.com/just4hh/K8S-no-hdd.git , если понадобится gitlab-ci дайте знать.

Формальное ТЗ: 
"Написать код для автоматизации процесса создания загрузочного ISO образа на базе Debian 12, в котором при загрузке будет автоматически установлен kubernetes и запущен демонстрационный pod c nginx. Должны использоваться: статический IP адрес локальной сети, приватный docker registry (docker.local) и репозиторий компании (repo.local). Kubernetes c ISO должен запускаться на машине без HDD, без доступа в интернет и каких-либо дополнительных действий пользователя по конфигурированию или запуску." 

Схожие задачи я уже решал поэтому особых проблем не возникло. На всякий случай погуглил на предмет существующих решений и даже спросил чатгпт - готового не нашлось. Принял решение допиливать на базе уже имеющихся собственных наработок.

Поскольку у меня эксплуатируется дистрибутив debian 12, то выбор между ручной работой на squashfs и live-build не стоял. В качестве фреймворка был использован live-build, который по опыту очень удобен для выполнения таких задач.

Общий концепт:
Сервер сборки ISO образа на базе Debian и live-build.
На загрузочном ISO: Debian 12, cri-o, Kubernetes 1.33, Flannel, no HDD usage, демо-pod c nginx.
При загрузке с ISO, с registry docker.local находящегося в локальной сети загружаются образы необходимые для работы kubernetes и приложения.
Успешным запуском является получение приветственного сообщения nginx на запрос вида http://<iso-ip>:<port> 

Почему был выбран kubernetes, а не minikube или схожие решения - хотелось сделать с пользой, возможно кому-то еще пригодится. Kubernetes cluster создается каждый раз новый, получая образа из registry в локальной сети, но это настраиваемый параметр. Использование docker registry также не является обязательным потому что ничто не мешает хранить используемые образы локально в дистрибутиве. Сri-o был выбран поскольку его минимальный набор функций позволит снизить накладные расходы, да и в целом сontainerd явно избыточен для этой задачи. Flannel так же выбран в силу простоты и легковесности решения. Демо pod использован типовой из документации kubernetes, с service NodePort для доступа из локальной сети.

Данное решение было опробовано в yandex.cloud, никаких особых проблем обнаружено не было - все работает. 
Возможно использование подобных ISO для тестирования или работы на VM без HDD в качестве эфемерных развертываний в недоверенной среде. Поднимать можно как control plaine так и worker node - выполнить задачу и удалить без возможности сохранения локальной копии инстанса. 

Файлы проекта 
git clone https://github.com/just4hh/K8S-no-hdd.git

Настроить bootstrap - infra/bootstrap. Здесь указывается платформа, дистрибутив, зеркало с которого берутся пакеты
Настройка сервиса производящего развертывание kubernetes - infra/k8s-init.sh
Настройка источника пакетов kubernetes и cri-o - infra/k8s.list
Настроить сетевой интерфейс - infra/net_int
Настроить DNS - infra/resolv.conf
Если ваш локальный registry использует https то файлы ca.crt и intermediate.crt следует добавить в директорию cert. При использовании публичных registry и специфичных версий следует внести соответствующие изменения в файл infra/kubeadm-config.yaml
Настройки kubernetes можно произвести в файле k8s/kubeadm-config.yaml
В зависимости от задач можно настроить параметры fstab в файле infra/fstab
Перечень устанавливаемых пакетов задается в файле infra/package-list
Очисткой занимается скрипт infra/cleanup.sh
При необходимости настройки удаленного доступа можно в файле infra/package-list раскомментировать строку #openssh-server и задать имя пользователя и пароль/сертификат в файле infra/k8s-init.sh

$bash ./build_k8s_iso.sh
P: Build completed successfully

Сборка занимает пару минут и в целом зависит от производительности сервера сборки.
Размер зависит от числа выбранных пакетов и может быть дополнительно уменьшен за счет оптимизации apt-recommends
/dev/loop0      303M  303M     0 100% /run/live/rootfs/filesystem.squashfs
Размер используемой RAM также может быть оптимизирован.

Запуск VM

$virt-install \
--name debian \
--description "k8s live" \
--os-variant=debian12 \
--ram=10000 \
--vcpus=2 \
--graphics none \
--disk none \
--cdrom live-amd64.hybrid.iso \
--network network=guest-net \
--transient


root@debian:~# kubectl get pods -A
NAMESPACE      NAME                               READY   STATUS    RESTARTS   AGE
demo           demo-deployment-6b9c59dbf7-lp4x9   1/1     Running   0          25s
kube-flannel   kube-flannel-ds-n6sq7              1/1     Running   0          25s
kube-system    coredns-6856d84b88-4hvvc           1/1     Running   0          25s
kube-system    coredns-6856d84b88-bdllp           1/1     Running   0          25s
kube-system    etcd-debian                        1/1     Running   0          31s
kube-system    kube-apiserver-debian              1/1     Running   0          31s
kube-system    kube-controller-manager-debian     1/1     Running   0          31s
kube-system    kube-proxy-ftlmb                   1/1     Running   0          25s
kube-system    kube-scheduler-debian              1/1     Running   0          31s

root@debian:~# df -h
Filesystem      Size  Used Avail Use% Mounted on
udev             64M     0   64M   0% /dev
tmpfs            64M  1.7M   63M   3% /run
/dev/sr0        363M  363M     0 100% /run/live/medium
/dev/loop0      303M  303M     0 100% /run/live/rootfs/filesystem.squashfs
tmpfs           4.8G  3.7G  1.1G  78% /run/live/overlay
overlay         4.8G  3.7G  1.1G  78% /
tmpfs           256M     0  256M   0% /dev/shm
tmpfs           5.0M     0  5.0M   0% /run/lock
tmpfs           512M     0  512M   0% /tmp
tmpfs           971M     0  971M   0% /run/user/1000
tmpfs           971M     0  971M   0% /run/user/1001
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/c99f2ac23d309319ce286426f974e1a93c349aa3f9bf91febb167097aea73ab4/userdata/shm
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/6e4eb096ee02715b0db0c70a5400f59162e09e654991857974a98af2c6348aef/userdata/shm
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/395040c43e619fcf8f6aed58686a9b0ef9c9f43dd01a22b9f4992666b45ec1df/userdata/shm
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/bb9a1eacdb4a28d757dc64225ac0e238724ea12d04d3101aea8de58d940f92b3/userdata/shm
tmpfs           8.7G   12K  8.7G   1% /var/lib/kubelet/pods/0657f761-6ce8-44ce-825e-30970d495fbd/volumes/kubernetes.io~projected/kube-api-access-qfrsv
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/ecbee56302a6d672eb577f19caca50d980555dcff25360690d79e5805517c9dc/userdata/shm
tmpfs           8.7G   12K  8.7G   1% /var/lib/kubelet/pods/da330eff-6ae7-4f14-8fc2-59e0dc7c1808/volumes/kubernetes.io~projected/kube-api-access-xcfmz
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/14a327596d2b17e45617cd07e3146118efa3b1c461a94432a8a41eb1e56a124e/userdata/shm
tmpfs           170M   12K  170M   1% /var/lib/kubelet/pods/abf725bd-f0ae-4faf-b8d5-1a3c59e94f4c/volumes/kubernetes.io~projected/kube-api-access-87nj9
tmpfs           170M   12K  170M   1% /var/lib/kubelet/pods/472a5004-d5d2-4b4a-b071-b35e23002da9/volumes/kubernetes.io~projected/kube-api-access-p4jt9
tmpfs           8.7G   12K  8.7G   1% /var/lib/kubelet/pods/2949e744-2e51-475f-b2f4-4354b2a3a869/volumes/kubernetes.io~projected/kube-api-access-sp2w5
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/f8d481a7fc4aa5d804586cc462d62c4a00b87269f7f68af8ec45748e1ac5324b/userdata/shm
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/189e0b36a5d83208bf8a67f11a022a71246f8776a42b4d29abcebc7cc23503d1/userdata/shm
shm              64M     0   64M   0% /run/containers/storage/vfs-containers/4c0e3f0143a5b273794b4d1c2b8dddad00fb5e6992d6e5a8bdb90944bf50aedd/userdata/shm


root@debian:~# free -m
               total        used        free      shared  buff/cache   available
Mem:            9707        4730        4643        3743        4386        4976
Swap:              0           0           0


dev@dev:~$ curl http://192.168.1.11:30080
<!DOCTYPE html>
<html>
<head>
<title>Welcome to nginx!</title>
<style>
html { color-scheme: light dark; }
body { width: 35em; margin: 0 auto;
font-family: Tahoma, Verdana, Arial, sans-serif; }
</style>
</head>
<body>
<h1>Welcome to nginx!</h1>
<p>If you see this page, the nginx web server is successfully installed and
working. Further configuration is required.</p>

<p>For online documentation and support please refer to
<a href="http://nginx.org/">nginx.org</a>.<br/>
Commercial support is available at
<a href="http://nginx.com/">nginx.com</a>.</p>

<p><em>Thank you for using nginx.</em></p>
</body>
</html>



Полезные ссылки:
https://live-team.pages.debian.net/live-manual/html/live-manual/index.en.html


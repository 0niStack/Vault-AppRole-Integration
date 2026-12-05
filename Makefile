.RECIPEPREFIX := >
.PHONY: help vault install enable test test-vault test-negative test-reboot all uninstall

help:
> @echo "make vault          01  Vault: secret, policy, AppRole   (admin machine)"
> @echo "make install        02  systemd + credentials             (app VM)"
> @echo "make enable         03  enable at boot + start            (app VM)"
> @echo "make test           04  run client + negative tests       (app VM)"
> @echo "make test-vault     04  show keys stored in Vault         (admin machine)"
> @echo "make test-reboot    04  wipe RAM file and re-fetch        (app VM)"
> @echo "make all            install + enable + test               (app VM)"
> @echo "make uninstall      remove everything from the app VM"

vault:
> ./01-vault/setup.sh

install:
> sudo -E ./02-systemd/install.sh

enable:
> sudo -E ./03-persist/enable.sh

test:
> sudo -E ./04-test/test.sh all

test-vault:
> ./04-test/test.sh vault

test-negative:
> ./04-test/test.sh negative

test-reboot:
> sudo -E ./04-test/test.sh reboot-sim

all: install enable test

uninstall:
> sudo -E ./uninstall.sh

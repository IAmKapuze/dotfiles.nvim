# IAmKapuze nvim dotfiles

## Installation

For Neovim 0.12.6. A fresh install uses the latest plugin versions allowed by
the config.

```sh
git clone https://github.com/IAmKapuze/dotfiles.nvim ~/.config/nvim
nvim
```

To use the saved plugin versions after cloning, or to roll back an existing
install, close Neovim and run:

```sh
cd ~/.config/nvim &&
  cp snapshots/lazy-lock.json lazy-lock.json &&
  nvim '+Lazy! restore'
```

Restart Neovim after the restore finishes.

let mapleader=" "

call plug#begin('~/.config/nvim/plugged')
    Plug 'tpope/vim-commentary'
    Plug 'tpope/vim-surround'
    Plug 'tommcdo/vim-exchange'
    Plug 'NoahTheDuke/vim-just'
    Plug 'machakann/vim-highlightedyank'
call plug#end()

set incsearch
set nu
set rnu
set scrolloff=5
set ignorecase

nmap S diw"0P
noremap Y "+y
vnoremap < <gv
vnoremap > >gv

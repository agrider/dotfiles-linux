# Make your directories and files access rights sane - 750
function setdfltperms() { chmod -R u=rwX,g=rX,o= "$@" ;}

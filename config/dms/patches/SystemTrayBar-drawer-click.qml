    enableBackgroundHover: true
    enableCursor: true
    onClicked: {
        if (!hasHiddenItems)
            return;
        if (!useOverflowPopup)
            menuOpen = !menuOpen;
        else if (menuOpen)
            menuOpen = false;
        else
            _openOverflowAt(root);
    }

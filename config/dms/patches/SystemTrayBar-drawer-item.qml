            Item {
                width: Math.round(Theme.barIconSize(root.barThickness, undefined, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale) * 0.7)
                height: root.barThickness
                visible: root.hasHiddenItems

                BarPillSurface {
                    id: caretButton
                    width: parent.width

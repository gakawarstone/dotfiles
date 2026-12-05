import QtQuick
import QtQuick.Shapes

Shape {
    implicitWidth: 24
    implicitHeight: 16
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "#252936"
        strokeColor: "#252936"
        strokeWidth: 0.5

        PathSvg {
            path: "M3.25 1.25 Q4.6 0.2 7.6 0.6 Q12 -0.15 16.4 0.6 Q19.4 0.2 20.75 1.25"
                + " C22.2 2.85 23.55 7.3 23.7 11.35 C23.85 14.3 23.15 15.65 21.6 15.7"
                + " C20.55 15.75 20.25 15.45 19.8 14.35 L18.2 11.5 Q17.55 10.2 16.15 10.2"
                + " H7.85 Q6.45 10.2 5.8 11.5 L4.2 14.35 C3.75 15.45 3.45 15.75 2.4 15.7"
                + " C0.85 15.65 0.15 14.3 0.3 11.35 C0.45 7.3 1.8 2.85 3.25 1.25 Z"
        }
    }

    ShapePath {
        fillColor: "#eef0f7"
        strokeWidth: -1

        PathSvg {
            // The light outer shell follows the two grips around the dark center.
            path: "M3.3 1.4 Q4.7 0.65 6.7 0.75 L7.15 3.95"
                + " C7.3 5.15 6.4 6.05 5.65 7.45 C4.55 9.5 3.75 12.95 2.65 15.25"
                + " C1.05 15.4 0.45 14.05 0.55 11.4 C0.7 7.6 1.95 3.3 3.3 1.4 Z"
                + " M20.7 1.4 Q19.3 0.65 17.3 0.75 L16.85 3.95"
                + " C16.7 5.15 17.6 6.05 18.35 7.45 C19.45 9.5 20.25 12.95 21.35 15.25"
                + " C22.95 15.4 23.55 14.05 23.45 11.4 C23.3 7.6 22.05 3.3 20.7 1.4 Z"
        }
    }

    ShapePath {
        fillColor: "#dce1ed"
        strokeColor: "#89b4fa"
        strokeWidth: 0.5

        PathSvg {
            path: "M7.35 0.75 Q12 0.2 16.65 0.75 L16.05 4.15 Q15.9 5.15 14.9 5.15"
                + " H9.1 Q8.1 5.15 7.95 4.15 Z"
        }
    }

    ShapePath {
        fillColor: "#747d91"
        strokeWidth: -1

        PathSvg {
            // The symmetric sticks sit below the touchpad, between the button groups.
            path: "M9.8 7.65 A1.35 1.35 0 1 0 7.1 7.65 A1.35 1.35 0 1 0 9.8 7.65 Z"
                + " M16.9 7.65 A1.35 1.35 0 1 0 14.2 7.65 A1.35 1.35 0 1 0 16.9 7.65 Z"
                + " M4.35 3.2 H5.15 V4.35 H6.3 V5.15 H5.15 V6.3 H4.35 V5.15 H3.2 V4.35 H4.35 Z"
                + " M19.85 3.55 A0.6 0.6 0 1 0 18.65 3.55 A0.6 0.6 0 1 0 19.85 3.55 Z"
                + " M19.85 5.95 A0.6 0.6 0 1 0 18.65 5.95 A0.6 0.6 0 1 0 19.85 5.95 Z"
                + " M18.65 4.75 A0.6 0.6 0 1 0 17.45 4.75 A0.6 0.6 0 1 0 18.65 4.75 Z"
                + " M21.05 4.75 A0.6 0.6 0 1 0 19.85 4.75 A0.6 0.6 0 1 0 21.05 4.75 Z"
        }
    }
}

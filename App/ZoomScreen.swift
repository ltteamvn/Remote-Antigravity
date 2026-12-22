import SwiftUI

struct ZoomScreen: UIViewRepresentable {
    let image: UIImage
    let reset: Int
    let tap: (CGFloat,CGFloat) -> Void

    func makeUIView(context:Context) -> CanvasView { CanvasView(frame:.zero) }
    func updateUIView(_ view:CanvasView, context:Context) {
        view.tap = tap
        view.picture.image = image
        if reset != view.reset {
            view.reset = reset
            view.fit = true
            view.previous = .zero
        }
        view.setNeedsLayout()
    }
}

final class CanvasView: UIScrollView, UIScrollViewDelegate {
    let picture = UIImageView()
    var tap: ((CGFloat,CGFloat) -> Void)?
    var previous = CGSize.zero
    var reset = 0
    var fit = false

    override init(frame:CGRect) {
        super.init(frame:frame)
        delegate = self
        backgroundColor = .black
        contentInsetAdjustmentBehavior = .never
        addSubview(picture)
        let single = UITapGestureRecognizer(target:self,action:#selector(click(_:)))
        let double = UITapGestureRecognizer(target:self,action:#selector(magnify(_:)))
        double.numberOfTapsRequired = 2
        single.require(toFail:double)
        addGestureRecognizer(single)
        addGestureRecognizer(double)
    }
    required init?(coder:NSCoder) { fatalError() }
    func viewForZooming(in scrollView:UIScrollView) -> UIView? { picture }
    func scrollViewDidZoom(_ scrollView:UIScrollView) {
        let x = max(0,(bounds.width-contentSize.width)/2)
        let y = max(0,(bounds.height-contentSize.height)/2)
        contentInset = UIEdgeInsets(top:y,left:x,bottom:y,right:x)
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        guard let size = picture.image?.size, bounds.width > 0, bounds.height > 0,
              previous != bounds.size || picture.bounds.size != size else { return }
        previous = bounds.size
        minimumZoomScale = 0.001
        maximumZoomScale = 10
        zoomScale = 1
        picture.frame = CGRect(origin:.zero,size:size)
        contentSize = size
        let scale = min(bounds.width/size.width,bounds.height/size.height)
        minimumZoomScale = scale
        maximumZoomScale = max(4,scale*10)
        zoomScale = fit ? scale : min(scale*4,bounds.height/size.height)
        fit = false
        scrollViewDidZoom(self)
        contentOffset = CGPoint(x:(contentSize.width-bounds.width)/2,y:(contentSize.height-bounds.height)/2)
    }
    @objc func click(_ g:UITapGestureRecognizer) {
        let p = g.location(in:picture)
        guard picture.bounds.contains(p) else { return }
        tap?(p.x/picture.bounds.width,p.y/picture.bounds.height)
    }
    @objc func magnify(_ g:UITapGestureRecognizer) {
        let p = g.location(in:picture)
        let z = min(maximumZoomScale,zoomScale*2)
        if z <= zoomScale { setZoomScale(minimumZoomScale,animated:true); return }
        let w = bounds.width/z, h = bounds.height/z
        zoom(to:CGRect(x:p.x-w/2,y:p.y-h/2,width:w,height:h),animated:true)
    }
}

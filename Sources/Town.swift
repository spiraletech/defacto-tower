import UIKit
import SpriteKit

private let cream = UIColor(red:0.96, green:0.87, blue:0.68, alpha:1)
private let forest = UIColor(red:0.16, green:0.24, blue:0.17, alpha:1)
private let charcoal = UIColor(red:0.15, green:0.14, blue:0.12, alpha:1)
private let gold = UIColor(red:0.73, green:0.59, blue:0.35, alpha:1)
private func serif(_ size: CGFloat, bold: Bool = false) -> UIFont {
    UIFont(name: bold ? "Georgia-Bold" : "Georgia", size: size) ?? .systemFont(ofSize:size, weight:bold ? .bold : .regular)
}
private struct Scenery: Decodable { let name:String; let x:Double; let y:Double; let depth:Double }
private struct Resident { let name:String, role:String, asset:String, lines:[String] }
private let residents = [
    Resident(name:"OP",role:"Software engineering",asset:"op",lines:["Welcome to Build Forge, Director. One solid foundation before a thousand features.","Every doorway and route should be deliberate. No walking through walls.","The native prototype keeps the engineering workstations outside this first playable slice."]),
    Resident(name:"SAELIS",role:"Memory & governance",asset:"saelis",lines:["Welcome home, Director. Memory first. Logic second.","Your visits are recorded locally. No external AI is connected to this town.","Verified progress is preserved. New ideas remain experiments until approved."]),
    Resident(name:"FORM",role:"Graphics & rendering",asset:"form",lines:["Main Avenue has a new autumn palette. Warm ochre, forest green and charcoal.","Our painterly isometric branch is separate from the Prime Human anatomy research.","Explore the street and plaza. The world is drawn from original layered sprites."])
]
private func texture(_ name:String)->SKTexture { let t=SKTexture(imageNamed:name); t.filteringMode = .nearest; return t }

final class TownScene: SKScene {
    private let world=SKNode(), eye=SKCameraNode()
    private var actor=SKSpriteNode(), npcs=[SKSpriteNode](), scenery=[SKSpriteNode]()
    private var last:TimeInterval=0, motion:TimeInterval=0, patrol:TimeInterval=0
    private var pending:Int?; private var talking:Int?; private var didStart=false
    private var targetMark:SKShapeNode?
    var onDialogue:((Int)->Void)?; var onStatus:((String)->Void)?
    private func p(_ x:Int32,_ y:Int32)->CGPoint { CGPoint(x:CGFloat(x-y)*44,y:-CGFloat(x+y)*22) }
    private func place(_ node:SKSpriteNode,_ x:Int32,_ y:Int32, animate:Bool){
        let point=p(x,y); node.zPosition=CGFloat(x+y)*10+5
        if animate {node.removeAction(forKey:"walk");node.run(.move(to:point,duration:0.18),withKey:"walk")} else {node.position=point}
    }
    override func didMove(to view:SKView){
        guard !didStart else{return};didStart=true
        backgroundColor=charcoal;addChild(world);addChild(eye);camera=eye
        let map=SKSpriteNode(texture:texture("ground"),size:CGSize(width:1100,height:720));map.position=CGPoint(x:0,y:-205);map.zPosition = -100;world.addChild(map)
        if let url=Bundle.main.url(forResource:"scenery",withExtension:"json"),let data=try? Data(contentsOf:url),let items=try? JSONDecoder().decode([Scenery].self,from:data){
            for item in items { let t=texture(item.name); let n=SKSpriteNode(texture:t);n.size=t.size();n.position=CGPoint(x:CGFloat(item.x),y:CGFloat(item.y));n.zPosition=CGFloat(item.depth)*10;world.addChild(n);scenery.append(n) }
        }
        town_reset();let defaults=UserDefaults.standard
        if defaults.object(forKey:"oil.player.x") != nil { _=town_restore(Int32(clamping:defaults.integer(forKey:"oil.player.x")),Int32(clamping:defaults.integer(forKey:"oil.player.y"))) }
        actor=makeActor("director");place(actor,town_x(),town_y(),animate:false)
        for i in residents.indices { let n=makeActor(residents[i].asset);place(n,town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:false);npcs.append(n) }
        fit();eye.position=CGPoint(x:actor.position.x*0.45,y:-230);onStatus?("Tap a street tile to walk · Tap a resident to talk")
    }
    private func makeActor(_ name:String)->SKSpriteNode {let n=SKSpriteNode(texture:texture(name),size:CGSize(width:64,height:86));n.anchorPoint=CGPoint(x:0.5,y:4.0/86.0);world.addChild(n);return n}
    private func fit(){eye.setScale(max(1.15,650/max(size.width,1)))}
    override func didChangeSize(_ oldSize:CGSize){super.didChangeSize(oldSize);if didStart{fit()}}
    func center(){eye.removeAllActions();eye.run(.move(to:CGPoint(x:actor.position.x*0.45,y:actor.position.y*0.35-130),duration:0.28))}
    func closeDialogue(){talking=nil;onStatus?("Tap a street tile to walk · Tap a resident to talk")}
    func approach(_ id:Int){
        guard didStart,residents.indices.contains(id) else{return};talking=nil;targetMark?.removeFromParent();pending=id
        if town_approach(Int32(id))==0 {pending=nil;onStatus?("No route to that resident");return}
        if town_near(Int32(id)) != 0 {open(id)} else {onStatus?("Walking to \(residents[id].name)…")}
    }
    private func open(_ id:Int){pending=nil;talking=id;targetMark?.removeFromParent();onDialogue?(id)}
    override func touchesEnded(_ touches:Set<UITouch>,with event:UIEvent?){
        guard didStart,talking==nil,let touch=touches.first else{return};let point=touch.location(in:world)
        for i in npcs.indices.sorted(by:{npcs[$0].zPosition>npcs[$1].zPosition}) {if npcs[i].contains(point){approach(i);return}}
        let xf=point.x/44, yf = -point.y/22;let x=Int32(((xf+yf)/2).rounded()),y=Int32(((yf-xf)/2).rounded());pending=nil
        targetMark?.removeFromParent(); if town_target(x,y)==0{onStatus?("That tile is blocked");return}
        let mark=SKShapeNode(ellipseOf:CGSize(width:43,height:20));mark.strokeColor=cream;mark.fillColor=gold.withAlphaComponent(0.18);mark.lineWidth=2;mark.position=p(x,y);mark.zPosition=CGFloat(x+y)*10+1;world.addChild(mark);targetMark=mark;onStatus?("Exploring Main Avenue")
    }
    override func update(_ currentTime:TimeInterval){
        guard didStart else{return};let dt=last==0 ? 0 : min(0.1,max(0,currentTime-last));last=currentTime
        guard talking==nil else{return};motion+=dt;patrol+=dt
        if motion>=0.20 {motion=0
            if town_step() != 0 {place(actor,town_x(),town_y(),animate:true);let d=UserDefaults.standard;d.set(Int(town_x()),forKey:"oil.player.x");d.set(Int(town_y()),forKey:"oil.player.y")}
            if town_has_path()==0 {targetMark?.removeFromParent();if let id=pending {if town_near(Int32(id)) != 0{open(id)}else{pending=nil;onStatus?("Resident moved. Tap to approach again.")}}}
        }
        if patrol>=2.1 {patrol=0;for i in npcs.indices where pending != i {if town_tick_npc(Int32(i)) != 0{place(npcs[i],town_npc_x(Int32(i)),town_npc_y(Int32(i)),animate:true)}}}
        if !eye.hasActions(){let goal=CGPoint(x:actor.position.x*0.55,y:actor.position.y*0.35-130);let f=CGFloat(min(1,dt*2.3));eye.position=CGPoint(x:eye.position.x+(goal.x-eye.position.x)*f,y:eye.position.y+(goal.y-eye.position.y)*f)}
    }
}

final class TownController:UIViewController {
    private let sk=SKView(), scene=TownScene();private let status=UILabel(), count=UILabel(), speaker=UILabel(), dialogue=UILabel(), portrait=UIImageView(), panel=UIStackView(), nextButton=UIButton(type:.system), close=UIButton(type:.system)
    private var selected:Int?, line=0
    private func label(_ text:String,_ size:CGFloat,_ bold:Bool=false)->UILabel {let l=UILabel();l.text=text;l.font=serif(size,bold:bold);l.textColor=cream;l.numberOfLines=0;return l}
    private func button(_ name:String,_ action:Selector)->UIButton {let b=UIButton(type:.system);b.setTitle(name,for:.normal);b.titleLabel?.font=serif(15,bold:true);b.tintColor=cream;b.backgroundColor=forest;b.layer.borderWidth=1;b.layer.borderColor=gold.cgColor;b.layer.cornerRadius=6;b.contentEdgeInsets=UIEdgeInsets(top:11,left:11,bottom:11,right:11);b.addTarget(self,action:action,for:.touchUpInside);return b}
    private func row(_ views:[UIView])->UIStackView {let s=UIStackView(arrangedSubviews:views);s.axis = .horizontal;s.spacing=8;s.alignment = .center;return s}
    override func viewDidLoad(){super.viewDidLoad();view.backgroundColor=charcoal;sk.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(sk)
        let safe=view.safeAreaLayoutGuide;NSLayoutConstraint.activate([sk.topAnchor.constraint(equalTo:view.topAnchor),sk.bottomAnchor.constraint(equalTo:view.bottomAnchor),sk.leadingAnchor.constraint(equalTo:view.leadingAnchor),sk.trailingAnchor.constraint(equalTo:view.trailingAnchor)])
        let title=label("DEFACTO TOWN",22,true), subtitle=label("HAKUI  /  OIL WORLD · R01",11);let header=UIStackView(arrangedSubviews:[title,subtitle]);header.axis = .vertical;header.spacing=3;header.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(header)
        let focus=button("Center",#selector(center));focus.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(focus)
        NSLayoutConstraint.activate([header.topAnchor.constraint(equalTo:safe.topAnchor,constant:12),header.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:16),focus.centerYAnchor.constraint(equalTo:header.centerYAnchor),focus.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-16),header.trailingAnchor.constraint(lessThanOrEqualTo:focus.leadingAnchor,constant:-8)])
        status.font=serif(12);status.textColor=cream;status.numberOfLines=2;count.font=serif(11);count.textColor=cream
        let staff=row([button("OP",#selector(op)),button("SAELIS",#selector(saelis)),button("FORM",#selector(form))]);staff.distribution = .fillEqually
        let info=UIStackView(arrangedSubviews:[status,count,staff]);info.axis = .vertical;info.spacing=8;info.layoutMargins=UIEdgeInsets(top:10,left:10,bottom:10,right:10);info.isLayoutMarginsRelativeArrangement=true;info.backgroundColor=forest;info.layer.borderWidth=2;info.layer.borderColor=gold.cgColor;info.layer.cornerRadius=8;info.translatesAutoresizingMaskIntoConstraints=false;view.addSubview(info)
        NSLayoutConstraint.activate([info.leadingAnchor.constraint(equalTo:safe.leadingAnchor,constant:12),info.trailingAnchor.constraint(equalTo:safe.trailingAnchor,constant:-12),info.bottomAnchor.constraint(equalTo:safe.bottomAnchor,constant:-10)])
        portrait.contentMode = .scaleAspectFit;portrait.layer.magnificationFilter = .nearest;portrait.translatesAutoresizingMaskIntoConstraints=false;portrait.widthAnchor.constraint(equalToConstant:76).isActive=true;portrait.heightAnchor.constraint(equalToConstant:100).isActive=true
        speaker.font=serif(16,bold:true);speaker.textColor=cream;speaker.numberOfLines=0;dialogue.font=serif(16);dialogue.textColor=cream;dialogue.numberOfLines=0
        let words=UIStackView(arrangedSubviews:[speaker,dialogue]);words.axis = .vertical;words.spacing=9;words.setContentCompressionResistancePriority(.required,for:.vertical)
        nextButton.setTitle("Next",for:.normal);close.setTitle("Close",for:.normal)
        for (b,a) in [(nextButton,#selector(advance)),(close,#selector(dismissDialogue))] {b.tintColor=cream;b.titleLabel?.font=serif(15,bold:true);b.backgroundColor=charcoal;b.layer.cornerRadius=5;b.contentEdgeInsets=UIEdgeInsets(top:10,left:16,bottom:10,right:16);b.addTarget(self,action:a,for:.touchUpInside)}
        let actions=row([close,nextButton]);actions.distribution = .fillEqually
        panel.axis = .vertical;panel.spacing=12;panel.addArrangedSubview(row([portrait,words]));panel.addArrangedSubview(actions);panel.backgroundColor=forest;panel.layer.borderWidth=3;panel.layer.borderColor=gold.cgColor;panel.layer.cornerRadius=9;panel.isLayoutMarginsRelativeArrangement=true;panel.layoutMargins=UIEdgeInsets(top:12,left:12,bottom:12,right:12);panel.translatesAutoresizingMaskIntoConstraints=false;panel.isHidden=true;view.addSubview(panel)
        NSLayoutConstraint.activate([panel.leadingAnchor.constraint(equalTo:info.leadingAnchor),panel.trailingAnchor.constraint(equalTo:info.trailingAnchor),panel.bottomAnchor.constraint(equalTo:info.bottomAnchor)])
        scene.scaleMode = .resizeFill;scene.onStatus={[weak self] in self?.status.text=$0};scene.onDialogue={[weak self] in self?.show($0)};sk.preferredFramesPerSecond=60;sk.ignoresSiblingOrder=true;sk.presentScene(scene);refreshCount()
    }
    private func refreshCount(){count.text="LOCAL ARCHIVE · \(UserDefaults.standard.integer(forKey:"oil.visits")) conversations"}
    private func show(_ id:Int){selected=id;line=0;portrait.image=UIImage(named:residents[id].asset);speaker.text="\(residents[id].name) · \(residents[id].role)";dialogue.text=residents[id].lines[line];nextButton.setTitle("Next",for:.normal);panel.isHidden=false;let d=UserDefaults.standard;d.set(d.integer(forKey:"oil.visits")+1,forKey:"oil.visits");refreshCount();UISelectionFeedbackGenerator().selectionChanged()}
    @objc private func advance(){guard let id=selected else{return};line+=1;if line>=residents[id].lines.count{dismissDialogue();return};dialogue.text=residents[id].lines[line];nextButton.setTitle(line==residents[id].lines.count-1 ? "Done" : "Next",for:.normal)}
    @objc private func dismissDialogue(){panel.isHidden=true;selected=nil;scene.closeDialogue()}
    @objc private func center(){scene.center()}
    @objc private func op(){dismissDialogue();scene.approach(0)}
    @objc private func saelis(){dismissDialogue();scene.approach(1)}
    @objc private func form(){dismissDialogue();scene.approach(2)}
    override var prefersStatusBarHidden:Bool{true}
    override var supportedInterfaceOrientations:UIInterfaceOrientationMask{.portrait}
}

@main final class AppDelegate:UIResponder,UIApplicationDelegate {
    var window:UIWindow?
    func application(_ application:UIApplication,didFinishLaunchingWithOptions launchOptions:[UIApplication.LaunchOptionsKey:Any]?=nil)->Bool {
        let w=UIWindow(frame:UIScreen.main.bounds);w.rootViewController=TownController();w.makeKeyAndVisible();window=w;return true
    }
}
